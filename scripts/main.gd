extends Node
## Runs everything: the start menu, the split screen, the rounds and the pause screen.

enum State { MENU, COUNTDOWN, FIGHT, ROUND_END, MATCH_END }
enum Mode { VERSUS, COMPUTER, PRACTICE, TEAM }      # 2 players; 1 player against the computer; targets; 2 players against the computer

const COLOURS := [Color("ffc83d"), Color("5fb4ff")]
const COMPUTER_COLOUR := Color("e86a5a")
const TEAM_COLOUR := Color("dfe6f2")
const TEAM_GAP := 8.0          # metres between two teammates at the start
## The computer's mechs: name, colour, paint. Repainted Rustbacks until the designer's other mechs are modelled.
const RIVALS := [
	["STORMCALLER", Color("b48cff"), Color("5f45a0")],
	["IRONCLAD", Color("e86a5a"), Color("a02a28")],
	["VIPER", Color("4fd0b0"), Color("14756a")],
]

var state := State.MENU
var mode := Mode.VERSUS
var solo := false              # one person playing: one view over the whole screen
var paused := false
var time_left := 0.0           # of the round
var wait := 0.0                # of the countdown or the end-of-round message
var wins := [0, 0]
var message := ""

var arena: Arena
var shots: Shots
var dust: Dust
var blasts: Blasts
var sound: Sound
var people := 2                # how many are playing: the first ones in `mechs`
var mechs: Array = []          # player 1, then player 2 and the computer's mechs or the practice targets
var brains: Array = []         # one for each of the computer's mechs
var _turn_left := 0.0          # until another computer mech gets the turn to shoot
var views: Array = []
var pads: Array = []           # connected controllers, first switched on first
var _order: Array = []         # every controller seen, so one that sleeps and wakes keeps its place
var _world: Node
var _back: ColorRect            # behind everything; hidden while the 3D is drawn straight to the screen
var _split: Control
var _overlay: Control
var _touch: TouchControls      # the tablet's on-screen controls, or null
var _watch: ScreenWatch        # keeps the tablet from slowing down, or null
var _menu: Control
var _menu_box: Control
var _buttons: VBoxContainer
var _title: Label
var _note: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Settings.read()
	Tablet.start(get_tree().root)
	Brain.rng.randomize()
	pads = Input.get_connected_joypads()
	pads.sort()
	_order = pads.duplicate()
	sound = Sound.new()
	add_child(sound)
	Input.joy_connection_changed.connect(_on_pad)
	_build_ui()
	show_menu()


# ---------- a match ----------

func start(what: Mode) -> void:
	_clear()
	mode = what
	solo = mode in [Mode.COMPUTER, Mode.PRACTICE]
	people = 1 if solo else 2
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
	blasts = Blasts.new()
	_world.add_child(blasts)
	shots.arena = arena
	if _touch:
		_touch.left_word = "HAMMER" if Settings.left[0] == Mech.HAMMER else "ROCKET"
	blasts.shots = shots
	shots.exploded.connect(blasts.burst)
	shots.smoked.connect(blasts.trail)
	shots.thumped.connect(blasts.thump)
	arena.broke.connect(blasts.wreck)
	arena.broke.connect(func(at: Vector3, _size: Vector3, _push: Vector3): sound.play_at("crate_break", at))
	for i in people:
		_add_mech("PLAYER %d" % (i + 1), i, COLOURS[i], _paint(i), Settings.mech[i], Settings.left[i])
	if solo:
		mechs[0].cam = Tuning.CAM_SOLO
	if mode == Mode.VERSUS:
		mechs[0].foes = [mechs[1]]
		mechs[1].foes = [mechs[0]]
	elif mode == Mode.PRACTICE:
		for i in 3:
			_add_mech("TARGET %d" % (i + 1), 1, Color("e07a6a"), Color("9c3b30")).input.scripted = true
	else:
		for i in Settings.opponents:
			_add_rival(i)
	if mode != Mode.VERSUS:
		for m: Mech in mechs.slice(0, people):
			m.team = 0
			m.foes = mechs.slice(people)
			m.mates = mechs.slice(0, people).filter(func(x): return x != m)
	shots.mechs = mechs
	assign_pads()
	sound.listeners = mechs.slice(0, people)
	for i in people:
		var v := PlayerView.new()
		v.mech = mechs[i]
		v.arena = arena
		v.whole = Tablet.on and solo
		v.process_mode = Node.PROCESS_MODE_PAUSABLE
		_split.add_child(v)
		views.append(v)
	_back.visible = not views[0].whole
	_layout()
	_menu.visible = false
	_set_paused(false)
	_start_round()
	if _watch:
		_watch.new_match()


## A player's mech wears its own paint. If both players pick the same mech, player 2 gets its second paint.
func _paint(i: int) -> Color:
	var twin: bool = i == 1 and not solo and Settings.mech[0] == Settings.mech[1]
	return Mech.KINDS[Settings.mech[i]].paint[1 if twin else 0]


func _add_mech(title: String, pid: int, colour: Color, paint: Color, kind := 0, left := 0) -> Mech:
	var m := Mech.new()
	m.kind = kind
	m.left = left
	m.name = title
	m.pid = pid
	m.team = pid
	m.colour = colour
	m.paint = paint
	m.shots = shots
	m.arena = arena
	m.knocked_out.connect(_on_knocked_out)
	m.stomped.connect(dust.burst)
	m.made_sound.connect(sound.play_at)
	m.input.invert_y = Settings.invert_y[pid]
	m.input.look_speed = Settings.look_speed[pid]
	m.input.aim_help = Settings.aim_help[pid]
	_world.add_child(m)
	mechs.append(m)
	return m


## One of the computer's mechs, with a Brain to press its buttons.
func _add_rival(i: int) -> void:
	var m := _add_mech(RIVALS[i][0], 1, RIVALS[i][1], RIVALS[i][2])
	m.max_health = (Tuning.TEAM_AI_HEALTH if mode == Mode.TEAM else Tuning.AI_HEALTH)[Settings.opponents - 1]
	m.power = (Tuning.TEAM_AI_POWER if mode == Mode.TEAM else Tuning.AI_POWER)[Settings.opponents - 1]
	m.cam = Tuning.CAM_GUN
	m.foes = mechs.slice(0, people)
	m.input.scripted = true
	var b := Brain.new()
	b.mech = m
	b.arena = arena
	b.skill = Tuning.SKILLS[Settings.skill]
	b.slot = i
	b.squad = brains
	m.add_child(b)
	brains.append(b)


func _start_round() -> void:
	shots.clear()
	arena.restore()
	if mode == Mode.PRACTICE:
		mechs[0].reset(Arena.SPAWNS[0], Mech.CHEST)
		for i in 3:
			_reset_target(i + 1)
	elif mode != Mode.VERSUS:
		for i in people:
			mechs[i].reset(Arena.SPAWNS[0] + Vector3((i - (people - 1) / 2.0) * TEAM_GAP, 0, 0), Arena.SPAWNS[1] + mechs[people].chest_up())
		Brain.deal(brains)
		for i in brains.size():
			var at: Vector3 = Arena.SPAWNS[1] + Vector3((i - (brains.size() - 1) / 2.0) * 4.0, 0, 0)
			mechs[people + i].reset(at, Arena.SPAWNS[0] + mechs[0].chest_up())
			brains[i].reset()
		_turn_left = 0.0
	else:
		for i in 2:
			mechs[i].reset(Arena.SPAWNS[i], Arena.SPAWNS[1 - i] + mechs[1 - i].chest_up())
	time_left = Tuning.ROUND_TIME
	wait = Tuning.COUNTDOWN
	state = State.COUNTDOWN
	_show_touch()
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
			message = "FIGHT!" if wait > 0.0 and mode != Mode.PRACTICE else ""
			if mode == Mode.PRACTICE:
				_run_targets(delta)
				return
			_turn_left -= delta
			if mode != Mode.VERSUS and _turn_left <= 0.0:
				_turn_left = Tuning.AI_TURN_TIME
				Brain.share_turns(brains, Tuning.SKILLS[Settings.skill].shooters * people)
			time_left = maxf(time_left - delta, 0.0)
			if time_left <= 0.0:
				# the side with the larger part of its health left wins
				var side := 1 if mode == Mode.VERSUS else people
				var a := _health_left(mechs.slice(0, side))
				var b := _health_left(mechs.slice(side))
				end_round(-1 if is_equal_approx(a, b) else (0 if a > b else 1), "TIME UP!  ")
		State.ROUND_END:
			wait -= delta
			if wait <= 0.0:
				if wins.max() >= Tuning.WINS_NEEDED:
					_end_match()
				else:
					_start_round()


## How much of its health a side has left, 0 to 1. A mech that is down counts as none.
func _health_left(side: Array) -> float:
	var sum := 0.0
	for m: Mech in side:
		sum += m.health / m.max_health / side.size()
	return sum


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
		message = why + "%s THE ROUND" % _winner_text(winner)


func _winner_text(side: int) -> String:
	if mode != Mode.VERSUS and side == 1:
		return "THE COMPUTER WINS"
	if mode == Mode.TEAM:
		return "YOUR TEAM WINS"
	return "%s WINS" % mechs[side].name


func _on_knocked_out(m: Mech, _by: Mech) -> void:
	if mode == Mode.PRACTICE:
		m.set_meta("back_in", Tuning.TARGET_RESPAWN)
		return
	var side := 1 if mode == Mode.VERSUS else people
	var out := func(x): return not x.alive
	if mechs.slice(0, side).all(out):
		end_round(1)
	elif mechs.slice(side).all(out):
		end_round(0)
	else:
		_turn_left = 0.0       # one of the computer's mechs is down: another takes its turn


func _end_match() -> void:
	state = State.MATCH_END
	message = ""
	_show_touch()
	_show_buttons("%s THE MATCH!" % _winner_text(0 if wins[0] > wins[1] else 1), [
		["PLAY AGAIN", start.bind(mode)], ["MAIN MENU", show_menu]])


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
	mechs[0].input.keyboard = not Tablet.on
	if solo:
		mechs[0].input.pad = pads[0] if pads.size() > 0 else PlayerInput.NO_PAD
		_show_touch()
		return
	var want := [PlayerInput.NO_PAD, PlayerInput.NO_PAD]
	if pads.size() == 1:
		want[1] = pads[0]
	elif pads.size() >= 2:
		want = [pads[0], pads[1]]
	for i in 2:
		mechs[i].input.pad = want[i]


## The tablet's on-screen controls: for one player without a controller, and only while playing.
func _show_touch() -> void:
	if not _touch:
		return
	var use: bool = solo and not mechs.is_empty() and mechs[0].input.pad == PlayerInput.NO_PAD
	if not mechs.is_empty():
		mechs[0].input.touch = _touch if use else null
	_touch.visible = use and not paused and state in [State.COUNTDOWN, State.FIGHT, State.ROUND_END]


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
	_show_touch()
	_note.text = _pad_note()
	if Tablet.on and state == State.MENU:
		show_menu()               # the two player buttons are only there with two controllers


func _pad_in_use(device: int) -> bool:
	return mechs.any(func(m): return m.input.pad == device)


func _pad_note() -> String:
	if Tablet.on:
		return ["Two Xbox controllers switched on add buttons for 2 players.", "1 controller found: it plays instead of the touch controls."][pads.size()] if pads.size() < 2 else "2 controllers found."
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
	# leaving the app, or the tablet's Back button
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_GO_BACK_REQUEST] and state in [State.COUNTDOWN, State.FIGHT] and not paused:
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
	_show_touch()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if yes or Tablet.on else Input.MOUSE_MODE_CAPTURED


func show_menu() -> void:
	_clear()
	state = State.MENU
	message = ""
	_show_touch()
	var alone := Tablet.on and pads.size() < 2      # on the tablet's own screen there is one player
	# each player's mech, and what it carries on its left side (until there is a garage)
	var who := [[_mech_text.bind(0, true), _next_mech.bind(0), _left_text.bind(0, true), _next_left.bind(0)]] if alone else [
		[_mech_text.bind(0), _next_mech.bind(0), _mech_text.bind(1), _next_mech.bind(1)],
		[_left_text.bind(0), _next_left.bind(0), _left_text.bind(1), _next_left.bind(1)]]
	var two := [] if alone else [["2P VERSUS", start.bind(Mode.VERSUS), "2P TEAM", start.bind(Mode.TEAM)]]
	_show_buttons("TITAN GUARD", who + two + [["1 PLAYER", start.bind(Mode.COMPUTER)],
		[_opponents_text, _next_opponents, _skill_text, _next_skill],      # side by side, or the menu gets taller than the screen
		["PRACTICE", start.bind(Mode.PRACTICE)], ["QUIT", get_tree().quit]], true)


func _clear() -> void:
	get_tree().paused = false
	paused = false
	sound.listeners = []
	for v in views:
		v.free()
	views.clear()
	_back.visible = true
	mechs.clear()
	brains.clear()
	if _world:
		_world.free()
		_world = null


## rows: ["TEXT", what it does] is a big button. [what it says, what changes it] (two
## functions) is a small button for a choice, which stays on screen and shows the new choice.
## Four functions are two such choices side by side, one for each player, and two big buttons fit side by side too.
func _show_buttons(title: String, rows: Array, options := false) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_title.text = title
	_note.text = _pad_note()
	for b in _buttons.get_children():
		_buttons.remove_child(b)
		b.queue_free()
	var first: Control = null      # the first big button
	for r in rows:
		if r[0] is Callable:
			if r.size() == 4:
				_pair(r[0], r[1], r[2], r[3])
			else:
				_choice(r[0], r[1])
			continue
		var to: Container = _buttons
		if r.size() == 4:
			to = HBoxContainer.new()
			to.add_theme_constant_override("separation", 14)
			_buttons.add_child(to)
		for i in range(0, r.size(), 2):
			var b := Button.new()
			b.text = r[i]
			b.custom_minimum_size = Vector2(223 if r.size() == 4 else 460, 70)
			b.add_theme_font_size_override("font_size", 30)
			b.pressed.connect(sound.play.bind("click"))
			b.pressed.connect(r[i + 1], CONNECT_DEFERRED)
			to.add_child(b)
			if first == null:
				first = b
	if options:
		var rows_for := 1 if (solo and state != State.MENU) or (Tablet.on and pads.size() < 2) else 2
		if rows_for == 1:
			_choice(_invert_text.bind(0, true), _flip_invert.bind(0))
			_look_slider(0)
			_choice(_help_text.bind(0, true), _next_help.bind(0))
		else:                  # side by side, or the menu gets taller than the screen
			_pair(_invert_text.bind(0), _flip_invert.bind(0), _invert_text.bind(1), _flip_invert.bind(1))
			_look_slider(0)
			_look_slider(1)
			_pair(_help_text.bind(0), _next_help.bind(0), _help_text.bind(1), _next_help.bind(1))
		var loud := func(): return "SOUND: " + Settings.VOLUMES[Settings.volume][0]
		var effects := func(): return "EFFECTS: " + Blasts.LEVELS[Settings.effects].name
		if Tablet.on:
			_pair(loud, _next_volume, func(): return "PICTURE: " + Tablet.PICTURES[Settings.picture].name, _next_picture)
			if state == State.MENU and pads.size() < 2:      # the speed test sits with what it measures
				_pair(effects, _next_effects, func(): return "SPEED TEST", _speed_test)
			else:
				_choice(effects, _next_effects)
		else:
			_pair(loud, _next_volume, effects, _next_effects)
	_menu.visible = true
	first.grab_focus()


## How high a small button is: on the tablet big enough for a finger, unless two controllers add more rows.
func _row() -> int:
	return 66 if Tablet.on and pads.size() < 2 else 50


## Two choices side by side, one for each player.
func _pair(says_1: Callable, change_1: Callable, says_2: Callable, change_2: Callable) -> void:
	var pair := HBoxContainer.new()
	pair.add_theme_constant_override("separation", 14)
	_buttons.add_child(pair)
	_choice(says_1, change_1, pair)
	_choice(says_2, change_2, pair)


func _choice(says: Callable, change: Callable, pair: Node = null) -> void:
	var b := Button.new()
	b.text = says.call()
	b.custom_minimum_size = Vector2(223 if pair else 460, _row())
	b.add_theme_font_size_override("font_size", 22)
	b.pressed.connect(func():
		change.call()
		sound.play("click")
		b.text = says.call())
	(pair if pair else _buttons).add_child(b)


## A bar that fills up, as big as a small button: left and right (or dragging it) change it.
func _look_slider(i: int) -> void:
	var s := HSlider.new()
	s.min_value = Tuning.LOOK_MIN
	s.max_value = Tuning.LOOK_MAX
	s.step = Tuning.LOOK_STEP
	s.value = Settings.look_speed[i]
	s.custom_minimum_size = Vector2(460, _row())
	for part in [["slider", Color("1a1d26")], ["grabber_area", Color("3a4a68")], ["grabber_area_highlight", Color("4a6494")]]:
		var box := StyleBoxFlat.new()
		box.bg_color = part[1]
		box.set_corner_radius_all(3)
		box.content_margin_top = _row() / 2.0
		box.content_margin_bottom = _row() / 2.0
		s.add_theme_stylebox_override(part[0], box)
	var handle := GradientTexture2D.new()
	handle.gradient = Gradient.new()
	handle.gradient.colors = [Color("dfe6f2"), Color("dfe6f2")]
	handle.width = 8
	handle.height = _row()
	for icon in ["grabber", "grabber_highlight", "grabber_disabled"]:
		s.add_theme_icon_override(icon, handle)
	var l := _label(s, 22)
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_constant_override("outline_size", 6)
	l.add_theme_color_override("font_outline_color", Color("0b0e16"))
	l.text = _look_text(i)
	s.value_changed.connect(func(v: float):
		_set_look(i, v)
		sound.play("click")
		l.text = _look_text(i))
	# the same outline as a highlighted button
	s.focus_entered.connect(s.queue_redraw)
	s.focus_exited.connect(s.queue_redraw)
	s.draw.connect(func():
		if s.has_focus():
			s.draw_style_box(s.get_theme_stylebox("focus", "Button"), Rect2(Vector2.ZERO, s.size)))
	_buttons.add_child(s)


func _look_text(i: int) -> String:
	return "PLAYER %d LOOK SENSITIVITY: %d%%" % [i + 1, roundi(Settings.look_speed[i] * 100.0)]


func _set_look(i: int, v: float) -> void:
	Settings.look_speed[i] = v
	Settings.write()
	if i < mechs.size():
		mechs[i].input.look_speed = v


func _help_text(i: int, alone := false) -> String:
	return ("AIM ASSIST: " if alone else "P%d ASSIST: " % (i + 1)) + Tuning.AIM_HELPS[Settings.aim_help[i]].name


func _next_help(i: int) -> void:
	Settings.aim_help[i] = (Settings.aim_help[i] + 1) % Tuning.AIM_HELPS.size()
	Settings.write()
	if i < mechs.size() and (i == 0 or not solo):
		mechs[i].input.aim_help = Settings.aim_help[i]


func _mech_text(i: int, alone := false) -> String:
	return ("MECH: " if alone else "P%d: " % (i + 1)) + Mech.KINDS[Settings.mech[i]].name


func _next_mech(i: int) -> void:
	Settings.mech[i] = (Settings.mech[i] + 1) % Mech.KINDS.size()
	Settings.write()


func _left_text(i: int, alone := false) -> String:
	return ("LEFT: " if alone else "P%d LEFT: " % (i + 1)) + Mech.LEFTS[Settings.left[i]]


func _next_left(i: int) -> void:
	Settings.left[i] = (Settings.left[i] + 1) % Mech.LEFTS.size()
	Settings.write()


func _opponents_text() -> String:
	return "AGAINST: %d MECH%s" % [Settings.opponents, "" if Settings.opponents == 1 else "S"]


func _next_opponents() -> void:
	Settings.opponents = Settings.opponents % 3 + 1
	Settings.write()


func _skill_text() -> String:
	return "SKILL: " + Tuning.SKILLS[Settings.skill].name


func _next_skill() -> void:
	Settings.skill = (Settings.skill + 1) % Tuning.SKILLS.size()
	Settings.write()


func _next_volume() -> void:
	Settings.volume = (Settings.volume + 1) % Settings.VOLUMES.size()
	Settings.write()
	sound.set_volume()


## Half a minute of a fight that plays itself, drawn in different ways, to find out what slows the tablet down.
func _speed_test() -> void:
	start.call_deferred(Mode.COMPUTER)
	var t := SpeedTest.new()
	t.main = self
	_overlay.add_child.call_deferred(t)


## How much smoke and wreckage a blast throws out.
func _next_effects() -> void:
	Settings.effects = (Settings.effects + 1) % Blasts.choices()
	Settings.write()


func _next_picture() -> void:
	Settings.picture = (Settings.picture + 1) % Tablet.PICTURES.size()
	Settings.write()
	for v in views:
		v.set_picture()


func _invert_text(i: int, alone := false) -> String:
	return ("UP/DOWN AIM: " if alone else "P%d AIM: " % (i + 1)) + ("INVERTED" if Settings.invert_y[i] else "NORMAL")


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
	_back = ColorRect.new()
	_back.color = Color("0b0e16")
	_back.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_back)
	_split = Control.new()
	_split.set_anchors_preset(Control.PRESET_FULL_RECT)
	_split.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_split)
	_overlay = Control.new()
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_draw_overlay)
	add_child(_overlay)
	if Tablet.on:
		_touch = TouchControls.new()
		_touch.visible = false
		_touch.pause_pressed.connect(pause.bind("PAUSED"))
		add_child(_touch)
		_watch = ScreenWatch.new()
		add_child(_watch)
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
	_buttons.add_theme_constant_override("separation", 9)
	col.add_child(_buttons)
	_note = _label(col, 22)
	_label(col, 22).text = "Left thumb: move, push further to sprint     Right thumb: drag to aim, also while holding FIRE or ROCKET" if Tablet.on else "Left stick: move, click it to sprint     Right stick: aim     RT: blaster     LT: rocket     A: jump     LB / RB: dodge left / right     X: reload     START: pause\n" \
		+ "WASD: move     Mouse: aim     Left button: blaster     Right button: rocket     Space: jump     Shift: sprint     Q / E: dodge     R: reload     Esc: pause     F11: full screen"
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
	if mode != Mode.PRACTICE:
		var colours := [TEAM_COLOUR if mode == Mode.TEAM else COLOURS[0], COLOURS[1] if mode == Mode.VERSUS else COMPUTER_COLOUR]
		_overlay.draw_rect(Rect2(mid - 150, 20, 300, 66), Color(0.05, 0.07, 0.12, 0.88))
		var t := int(ceilf(time_left))
		_overlay.draw_string(font, Vector2(mid - 60, 69), "%d:%02d" % [t / 60, t % 60], HORIZONTAL_ALIGNMENT_CENTER, 120, 44)
		for p in 2:
			for i in Tuning.WINS_NEEDED:
				var at := Vector2(mid + (-1 if p == 0 else 1) * (84 + i * 34), 53)
				_overlay.draw_arc(at, 11, 0, TAU, 24, colours[p], 3.0, true)
				if wins[p] > i:
					_overlay.draw_circle(at, 11, colours[p])
	if Tablet.on:      # so we can tell how well the tablet copes
		_overlay.draw_string(font, Vector2(mid - 260, 62), "%d FPS" % Engine.get_frames_per_second(), HORIZONTAL_ALIGNMENT_RIGHT, 100, 22, Color(1, 1, 1, 0.7))
	if message != "":
		var c := Color.WHITE
		_overlay.draw_string_outline(font, Vector2(0, 400), message, HORIZONTAL_ALIGNMENT_CENTER, mid * 2, 84, 18, Color(0, 0, 0, 0.8))
		_overlay.draw_string(font, Vector2(0, 400), message, HORIZONTAL_ALIGNMENT_CENTER, mid * 2, 84, c)
