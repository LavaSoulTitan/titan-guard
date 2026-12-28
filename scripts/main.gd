extends Node
## Runs everything: the start menu, the split screen, the rounds and the pause screen.

enum State { MENU, COUNTDOWN, FIGHT, ROUND_END, MATCH_END }

const COLOURS := [Color("ffc83d"), Color("5fb4ff")]

var state := State.MENU
var solo := false
var paused := false
var time_left := 0.0           # of the round
var wait := 0.0                # of the countdown or the end-of-round message
var wins := [0, 0]
var message := ""

var arena: Arena
var shots: Shots
var dust: Dust
var sound: Sound
var mechs: Array = []          # player 1, player 2 (or practice targets)
var views: Array = []
var pads: Array = []           # connected controllers, first switched on first
var _order: Array = []         # every controller seen, so one that sleeps and wakes keeps its place
var _world: Node
var _split: Control
var _overlay: Control
var _menu: Control
var _menu_box: Control
var _buttons: VBoxContainer
var _title: Label
var _note: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Settings.read()
	pads = Input.get_connected_joypads()
	pads.sort()
	_order = pads.duplicate()
	sound = Sound.new()
	add_child(sound)
	Input.joy_connection_changed.connect(_on_pad)
	_build_ui()
	show_menu()


# ---------- a match ----------

func start(one_player: bool) -> void:
	_clear()
	solo = one_player
	wins = [0, 0]
	_world = Node.new()
	_world.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_world)
	arena = Arena.new()
	_world.add_child(arena)
	shots = Shots.new()
	_world.add_child(shots)
	shots.made_sound.connect(sound.play_at)
	dust = Dust.new()
	_world.add_child(dust)
	if solo:
		_add_mech("PLAYER 1", 0, COLOURS[0])
		for i in 3:
			_add_mech("TARGET %d" % (i + 1), 1, Color("e07a6a")).input.scripted = true
		mechs[0].cam = Tuning.CAM_SOLO
		mechs[0].foes = mechs.slice(1)
	else:
		for i in 2:
			_add_mech("PLAYER %d" % (i + 1), i, COLOURS[i])
		mechs[0].foes = [mechs[1]]
		mechs[1].foes = [mechs[0]]
	assign_pads()
	sound.listeners = [mechs[0]] if solo else mechs.duplicate()
	for i in (1 if solo else 2):
		var v := PlayerView.new()
		v.mech = mechs[i]
		v.arena = arena
		v.process_mode = Node.PROCESS_MODE_PAUSABLE
		_split.add_child(v)
		views.append(v)
	_layout()
	_menu.visible = false
	_set_paused(false)
	_start_round()


func _add_mech(title: String, pid: int, colour: Color) -> Mech:
	var m := Mech.new()
	m.name = title
	m.pid = pid
	m.colour = colour
	m.shots = shots
	m.knocked_out.connect(_on_knocked_out)
	m.stomped.connect(dust.burst)
	m.made_sound.connect(sound.play_at)
	m.input.invert_y = Settings.invert_y[pid]
	_world.add_child(m)
	mechs.append(m)
	return m


func _start_round() -> void:
	shots.clear()
	if solo:
		mechs[0].reset(Arena.SPAWNS[0], Mech.CHEST)
		for i in 3:
			_reset_target(i + 1)
	else:
		for i in 2:
			mechs[i].reset(Arena.SPAWNS[i], Arena.SPAWNS[1 - i] + Mech.CHEST)
	time_left = Tuning.ROUND_TIME
	wait = Tuning.COUNTDOWN
	state = State.COUNTDOWN
	_let_act(false)


func _reset_target(i: int) -> void:
	mechs[i].reset([Vector3(-6, 0, 0), Vector3(12, 0, -8), Vector3(-20, 0, -14)][i - 1], Arena.SPAWNS[0])


func _let_act(yes: bool) -> void:
	for m in mechs:
		m.can_act = yes


func _process(delta: float) -> void:
	_overlay.queue_redraw()
	if paused or state == State.MENU:
		return
	match state:
		State.COUNTDOWN:
			wait -= delta
			var n := str(int(ceilf(wait)))
			if n != message and wait > 0.0:
				sound.play("count")
			message = n
			if wait <= 0.0:
				sound.play("go")
				state = State.FIGHT
				wait = 0.8
				_let_act(true)
		State.FIGHT:
			wait -= delta
			message = "FIGHT!" if wait > 0.0 and not solo else ""
			if solo:
				_run_targets(delta)
				return
			time_left = maxf(time_left - delta, 0.0)
			if time_left <= 0.0:
				var a: float = mechs[0].health
				var b: float = mechs[1].health
				end_round(-1 if is_equal_approx(a, b) else (0 if a > b else 1), "TIME UP!  ")
		State.ROUND_END:
			wait -= delta
			if wait <= 0.0:
				if wins.max() >= Tuning.WINS_NEEDED:
					_end_match()
				else:
					_start_round()


## winner: 0 or 1, or -1 for a draw (the round is played again).
func end_round(winner: int, why := "") -> void:
	if state != State.FIGHT:
		return
	_let_act(false)
	state = State.ROUND_END
	wait = Tuning.ROUND_END_TIME
	if winner < 0:
		sound.play("draw")
		message = why + "DRAW, PLAY IT AGAIN"
	else:
		wins[winner] += 1
		sound.play("round_won")
		message = why + "%s WINS THE ROUND" % mechs[winner].name


func _on_knocked_out(m: Mech, _by: Mech) -> void:
	if solo:
		m.set_meta("back_in", Tuning.TARGET_RESPAWN)
	else:
		end_round(1 - mechs.find(m))


func _end_match() -> void:
	state = State.MATCH_END
	message = ""
	_show_buttons("%s WINS THE MATCH!" % mechs[0 if wins[0] > wins[1] else 1].name, [
		["PLAY AGAIN", start.bind(false)], ["MAIN MENU", show_menu]])


## Practice targets: one stands still, two walk from side to side. They never shoot.
func _run_targets(delta: float) -> void:
	for i in range(1, mechs.size()):
		var t: Mech = mechs[i]
		if t.alive:
			t.input.move.x = 0.0 if i == 1 else signf(sin(Time.get_ticks_msec() / 1000.0 * 1.3 + i * 2.0)) * 0.6
		else:
			t.set_meta("back_in", t.get_meta("back_in", 0.0) - delta)
			if t.get_meta("back_in") <= 0.0:
				_reset_target(i)


# ---------- controllers ----------

## Two controllers: one each (the first switched on is player 1).
## One controller: player 2 has it and player 1 has the keyboard and mouse.
## One player: the first controller and the keyboard both work.
## Player 1 can always use the keyboard and mouse as well.
func assign_pads() -> void:
	if mechs.is_empty():
		return
	mechs[0].input.keyboard = true
	if solo:
		mechs[0].input.pad = pads[0] if pads.size() > 0 else PlayerInput.NO_PAD
		return
	var want := [PlayerInput.NO_PAD, PlayerInput.NO_PAD]
	if pads.size() == 1:
		want[1] = pads[0]
	elif pads.size() >= 2:
		want = [pads[0], pads[1]]
	for i in 2:
		mechs[i].input.pad = want[i]


func _on_pad(device: int, connected: bool) -> void:
	var playing := state != State.MENU and state != State.MATCH_END
	if connected:
		if not device in pads:
			if not device in _order:
				_order.append(device)
			pads.append(device)
			pads.sort_custom(func(x, y): return _order.find(x) < _order.find(y))
		# in a match, give it to the player whose controller went missing
		if playing:
			var need := [0] if solo else ([0, 1] if pads.size() >= 2 else [1])
			for i in need:
				if mechs[i].input.pad == PlayerInput.NO_PAD and not _pad_in_use(device):
					mechs[i].input.pad = device
	else:
		pads.erase(device)
		for m in mechs:
			if m.input.pad == device:
				m.input.pad = PlayerInput.NO_PAD
				if playing:
					pause("%s: CONTROLLER SWITCHED OFF" % m.name)
	_note.text = _pad_note()


func _pad_in_use(device: int) -> bool:
	return mechs.any(func(m): return m.input.pad == device)


func _pad_note() -> String:
	match pads.size():
		0: return "No controllers found. Switch on two Xbox controllers to play with 2 players."
		1: return "1 controller found. 2 players: player 1 uses the keyboard and mouse, player 2 the controller."
	return "2 controllers found: one each. The first one switched on is player 1."


# ---------- menus and pause ----------

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not mechs.is_empty():
		mechs[0].input.mouse += event.relative
	var start_pressed: bool = event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_START
	var esc: bool = event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE
	if (start_pressed or esc) and state != State.MENU and state != State.MATCH_END:
		get_viewport().set_input_as_handled()
		if paused:
			resume()
		else:
			pause()
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F11:
		var full := get_window().mode == Window.MODE_FULLSCREEN
		get_window().mode = Window.MODE_WINDOWED if full else Window.MODE_FULLSCREEN


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and state in [State.COUNTDOWN, State.FIGHT] and not paused:
		pause()


func pause(why := "PAUSED") -> void:
	_set_paused(true)
	_show_buttons(why, [["CARRY ON", resume], ["MAIN MENU", show_menu]], true)


func resume() -> void:
	_menu.visible = false
	_set_paused(false)


func _set_paused(yes: bool) -> void:
	paused = yes
	get_tree().paused = yes
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if yes else Input.MOUSE_MODE_CAPTURED


func show_menu() -> void:
	_clear()
	state = State.MENU
	message = ""
	_show_buttons("TITAN GUARD", [["2 PLAYERS", start.bind(false)],
		["1 PLAYER PRACTICE", start.bind(true)], ["QUIT", get_tree().quit]], true)


func _clear() -> void:
	get_tree().paused = false
	paused = false
	sound.listeners = []
	for v in views:
		v.free()
	views.clear()
	mechs.clear()
	if _world:
		_world.free()
		_world = null


func _show_buttons(title: String, rows: Array, options := false) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_title.text = title
	_note.text = _pad_note()
	for b in _buttons.get_children():
		_buttons.remove_child(b)
		b.queue_free()
	for r in rows:
		var b := Button.new()
		b.text = r[0]
		b.custom_minimum_size = Vector2(460, 70)
		b.add_theme_font_size_override("font_size", 30)
		b.pressed.connect(sound.play.bind("click"))
		b.pressed.connect(r[1], CONNECT_DEFERRED)
		_buttons.add_child(b)
	if options:
		for i in (1 if solo and state != State.MENU else 2):
			var b := Button.new()
			b.text = _invert_text(i)
			b.custom_minimum_size = Vector2(460, 50)
			b.add_theme_font_size_override("font_size", 22)
			b.pressed.connect(func():
				sound.play("click")
				_flip_invert(i)
				b.text = _invert_text(i))
			_buttons.add_child(b)
		var vol := Button.new()
		vol.text = "SOUND: " + Settings.VOLUMES[Settings.volume][0]
		vol.custom_minimum_size = Vector2(460, 50)
		vol.add_theme_font_size_override("font_size", 22)
		vol.pressed.connect(func():
			_next_volume()
			vol.text = "SOUND: " + Settings.VOLUMES[Settings.volume][0])
		_buttons.add_child(vol)
	_menu.visible = true
	_buttons.get_child(0).grab_focus()


func _next_volume() -> void:
	Settings.volume = (Settings.volume + 1) % Settings.VOLUMES.size()
	Settings.write()
	sound.set_volume()
	sound.play("click")


func _invert_text(i: int) -> String:
	return "PLAYER %d UP/DOWN AIM: %s" % [i + 1, "INVERTED" if Settings.invert_y[i] else "NORMAL"]


func _flip_invert(i: int) -> void:
	Settings.invert_y[i] = not Settings.invert_y[i]
	Settings.write()
	if i < mechs.size():
		mechs[i].input.invert_y = Settings.invert_y[i]


func _build_ui() -> void:
	# A presses the highlighted button, whatever the project's input settings say
	var a := InputEventJoypadButton.new()
	a.device = -1
	a.button_index = JOY_BUTTON_A
	if not InputMap.action_has_event("ui_accept", a):
		InputMap.action_add_event("ui_accept", a)
	var back := ColorRect.new()
	back.color = Color("0b0e16")
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	_split = Control.new()
	_split.set_anchors_preset(Control.PRESET_FULL_RECT)
	_split.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_split)
	_overlay = Control.new()
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_draw_overlay)
	add_child(_overlay)
	_menu = ColorRect.new()
	_menu.color = Color(0.04, 0.05, 0.09, 0.82)
	_menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_menu)
	var centre := CenterContainer.new()
	_menu.add_child(centre)
	_menu_box = centre
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 26)
	centre.add_child(col)
	_title = _label(col, 64)
	_buttons = VBoxContainer.new()
	_buttons.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_buttons.add_theme_constant_override("separation", 14)
	col.add_child(_buttons)
	_note = _label(col, 22)
	_label(col, 22).text = "Left stick: move     Right stick: aim     RT: fire     A: jump     START: pause\n" \
		+ "WASD: move     Mouse: aim     Left button: fire     Space: jump     Esc: pause     F11: full screen"
	_split.resized.connect(_layout)
	_layout()


func _label(to: Node, font_size: int) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", font_size)
	to.add_child(l)
	return l


## Side by side with a thin gap, or one view over the whole screen.
func _layout() -> void:
	var s := _split.size
	# the menu is laid out for a 1080 high screen, then scaled (so it isn't tiny on a 4K one)
	var k := maxf(s.y / 1080.0, 0.1)
	_menu_box.scale = Vector2(k, k)
	_menu_box.size = s / k
	var gap := 4.0
	for i in views.size():
		var w := s.x if views.size() == 1 else floorf((s.x - gap) / 2.0)
		views[i].position = Vector2(i * (w + gap), 0)
		views[i].size = Vector2(w, s.y)


## The clock, the round wins and the big messages, shared by both players.
func _draw_overlay() -> void:
	if state == State.MENU:
		return
	var k := _overlay.size.y / 1080.0
	var mid := _overlay.size.x / k / 2.0
	_overlay.draw_set_transform(Vector2.ZERO, 0.0, Vector2(k, k))
	var font := ThemeDB.fallback_font
	if not solo:
		_overlay.draw_rect(Rect2(mid - 150, 20, 300, 66), Color(0.05, 0.07, 0.12, 0.88))
		var t := int(ceilf(time_left))
		_overlay.draw_string(font, Vector2(mid - 60, 69), "%d:%02d" % [t / 60, t % 60], HORIZONTAL_ALIGNMENT_CENTER, 120, 44)
		for p in 2:
			for i in Tuning.WINS_NEEDED:
				var at := Vector2(mid + (-1 if p == 0 else 1) * (84 + i * 34), 53)
				_overlay.draw_arc(at, 11, 0, TAU, 24, COLOURS[p], 3.0, true)
				if wins[p] > i:
					_overlay.draw_circle(at, 11, COLOURS[p])
	if message != "":
		var c := Color.WHITE
		_overlay.draw_string_outline(font, Vector2(0, 400), message, HORIZONTAL_ALIGNMENT_CENTER, mid * 2, 84, 18, Color(0, 0, 0, 0.8))
		_overlay.draw_string(font, Vector2(0, 400), message, HORIZONTAL_ALIGNMENT_CENTER, mid * 2, 84, c)
