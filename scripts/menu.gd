class_name Menu
extends Control
## The home screen and every other screen with buttons: garage, settings, controls, pause and the end of a match.
## Up and down go through the buttons in the order they were made. Left and right change a choice, or move along a row of
## buttons. A chooses, B goes back. Everything is laid out for a 1080 high screen and then scaled.

enum Page { HOME, GARAGE, SETTINGS, CONTROLS, PAUSE, END, CHALLENGE }

const GOLD := Color("ffc83d")
const BLUE := Color("7cc4ff")
const PALE := Color("b4c1d6")
const CARD := Color("101826ee")
const ROW := Color("22304a")
const PLAYERS := [GOLD, BLUE]
const EDGE := 56.0             # from the edge of the screen
const COLUMN := 660.0          # how wide the list on the left is
const HINT := 62.0             # the strip along the bottom

var main: Node
var page := Page.HOME
var stops: Array = []          # what up and down go through: rows of one or more buttons
var choices := {}              # "SKILL", "P1 MECH"...: the button that changes it
var _under := Page.HOME        # the screen that settings and controls go back to: HOME or PAUSE
var _said := ""                # the title of the pause or end screen
var _spots := {}               # page -> the stop that was highlighted, for coming back to it
var _stage: MenuStage          # the mechs behind the home screen
var _shade := ColorRect.new()
var _left_shade := TextureRect.new()
var _box := Control.new()      # everything with words, 1080 high
var _col: VBoxContainer
var _tags: Array = []
var _bays: Array = []          # the garage: each player's selectors: mech, left, right, back
var _split: ColorRect          # the line between two players' halves of the garage
var _strip: Control
var _bold: Font = load("res://fonts/chakra_petch_700.woff2")
var _stick_held := false
var _b_held := false
var _opened := 0               # when this screen appeared, ms


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	theme = Theme.new()
	theme.default_font = load("res://fonts/chakra_petch_600.woff2")
	_shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_shade)
	var fade := GradientTexture2D.new()
	fade.gradient = Gradient.new()
	fade.gradient.offsets = [0.0, 0.65, 1.0]
	fade.gradient.colors = [Color("0b1220e6"), Color("0b1220b0"), Color("0b122000")]
	_left_shade.texture = fade
	_left_shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_left_shade.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_left_shade)
	_box.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_box)
	resized.connect(_layout)


# ---------- going from screen to screen ----------

func home() -> void:
	_under = Page.HOME
	_go(Page.HOME)


func pause(why: String) -> void:
	_under = Page.PAUSE
	_said = why
	_spots.erase(Page.PAUSE)
	_go(Page.PAUSE)


func match_end(who_won: String) -> void:
	_said = who_won
	_spots.erase(Page.END)
	_go(Page.END)


func close() -> void:
	visible = false
	_drop_stage()


## Make the screen again, after a controller came or went.
func refresh() -> void:
	if visible:
		_go(page)


## B, Esc or the tablet's Back button.
func back() -> void:
	match page:
		Page.CONTROLS: _go(Page.SETTINGS)
		Page.GARAGE, Page.SETTINGS, Page.CHALLENGE: _go(_under)
		Page.PAUSE: main.resume()


func _go(to: Page) -> void:
	_remember()
	page = to
	_opened = Time.get_ticks_msec()
	visible = true
	for n in _box.get_children():
		_box.remove_child(n)
		n.queue_free()
	stops.clear()
	choices.clear()
	_tags.clear()
	_bays.clear()
	_split = null
	_col = VBoxContainer.new()
	_col.add_theme_constant_override("separation", 10)
	_box.add_child(_col)
	match page:
		Page.HOME: _home()
		Page.GARAGE: _garage()
		Page.SETTINGS: _settings()
		Page.CONTROLS: _controls()
		Page.PAUSE: _pause()
		Page.END: _end()
		Page.CHALLENGE: _challenge()
	_hints()
	_link()
	_set_stage()
	_layout()
	_stops_at(_spots.get(page, 0)).grab_focus()


func _remember() -> void:
	for i in stops.size():
		for b: Control in stops[i]:
			if b.has_focus():
				_spots[page] = i


func _stops_at(i: int) -> Control:
	return stops[clampi(i, 0, stops.size() - 1)][0]


## How many players choose for themselves. The tablet only ever has one (the parent, 2027-01-01).
func _people() -> int:
	return 1 if Tablet.on else 2


# ---------- the screens ----------

func _home() -> void:
	_title("TITAN", "GUARD")
	if _people() == 2:
		_way("2 PLAYERS", "Against each other", main.start.bind(main.Mode.VERSUS))
		_way("TEAM", "2 players against the computer", main.start.bind(main.Mode.TEAM), true)
	_way("1 PLAYER", "Against the computer", main.start.bind(main.Mode.COMPUTER), true)
	_way("CHALLENGE", "Fight your way to a boss", _go.bind(Page.CHALLENGE))
	_way("PRACTICE", "Targets that don't shoot", main.start.bind(main.Mode.PRACTICE))
	_buttons([["GARAGE", _go.bind(Page.GARAGE)], ["SETTINGS", _go.bind(Page.SETTINGS)], ["QUIT", get_tree().quit]])


## Each player picks a mech and what it carries in each of its three places. The mech stands big in the middle of that
## player's part of the screen and wears it at once, with a small selector beside each place (the parent, 2027-01-01,
## after trying them stacked under the mech): the player's own and the mech's name above, the two sides at its hips, the
## back under its feet. While the back is being chosen the mech turns round to show it. _put_bays puts them there.
const BACKS := ["EMPTY"]       # nothing goes on the back yet
const SLOT := 70.0             # how high a selector is
const CHIP := 265.0            # and how wide
func _garage() -> void:
	for i in _people():
		var p := "P%d " % (i + 1)
		var bay := {}
		bay.mech = _slot(_box, "", "PLAYER %d" % (i + 1), p + "MECH", Mech.KINDS.map(func(k): return k.name), func(): return Settings.mech, i, PLAYERS[i])
		bay.left = _slot(_box, "LT", "LEFT SIDE", p + "LEFT", Mech.PARTS, func(): return Settings.left, i)
		bay.right = _slot(_box, "RT", "RIGHT SIDE", p + "RIGHT", Mech.PARTS, func(): return Settings.right, i)
		bay.back = _slot(_box, "", "BACK", p + "BACK", BACKS, func(): return [0, 0], i)
		for b: Button in bay.values():
			b.size_flags_horizontal = SIZE_FILL
		bay.back.focus_entered.connect(_show_back.bind(i, true))
		bay.back.focus_exited.connect(_show_back.bind(i, false))
		_bays.append(bay)
	if _people() == 2:
		_split = ColorRect.new()
		_split.color = Color("0b1220")
		_split.mouse_filter = MOUSE_FILTER_IGNORE
		_box.add_child(_split)
	_buttons([["DONE", back]])


func _show_back(i: int, on: bool) -> void:
	if _stage:
		_stage.show_back(i, on)


## Each selector beside its part of the mech, wherever the mech is on this shape of screen.
func _put_bays() -> void:
	if not _stage or page != Page.GARAGE:
		return
	var k := _k()
	for i in _bays.size():
		var bay: Dictionary = _bays[i]
		var feet := _stage.on_screen(i, 0.0) / k
		var hip := _stage.on_screen(i, 2.3) / k
		for b: Button in bay.values():
			b.size = Vector2(CHIP, SLOT)
		bay.mech.size.x = CHIP + 70.0
		bay.mech.position = Vector2(feet.x - bay.mech.size.x / 2.0, 18.0)
		bay.right.position = Vector2(feet.x - 200.0 - CHIP, hip.y - SLOT / 2.0)       # the mech's right is on our left
		bay.left.position = Vector2(feet.x + 200.0, hip.y - SLOT / 2.0)
		bay.back.position = Vector2(feet.x - CHIP / 2.0, minf(feet.y + 30.0, _col.position.y - SLOT - 14.0))
		var span := _box.size.x / _bays.size()      # each stays on its own player's part of the screen
		for b: Button in bay.values():
			b.position.x = clampf(b.position.x, span * i + 14.0, span * (i + 1) - 14.0 - b.size.x)


func _settings() -> void:
	_title("SETTINGS")
	var alone: bool = _people() == 1 or (_under == Page.PAUSE and main.solo)
	var side := HBoxContainer.new()
	side.add_theme_constant_override("separation", 24)
	_col.add_child(side)
	for i in (1 if alone else 2):
		var card := _card(side, "PLAYER %d" % (i + 1), PLAYERS[i])
		var p := "P%d " % (i + 1)
		_look_slider(card, i)
		_choice(card, "UP / DOWN AIM", p + "AIM", ["NORMAL", "INVERTED"], func(): return Settings.invert_y, i)
		_choice(card, "AIM ASSIST", p + "ASSIST", Tuning.AIM_HELPS.map(func(a): return a.name), func(): return Settings.aim_help, i)
	var both := _card(_col, "SOUND AND PICTURE", Color.WHITE)
	_row(both, "SOUND", "SOUND", Settings.VOLUMES.map(func(v): return v[0]), func(): return Settings.volume, func(v): Settings.volume = v)
	_row(both, "EFFECTS", "EFFECTS", range(Blasts.choices()).map(func(i): return Blasts.LEVELS[i].name), func(): return Settings.effects, func(v): Settings.effects = v)
	if Tablet.on:
		_row(both, "PICTURE", "PICTURE", Tablet.PICTURES.map(func(p): return p.name), func(): return Settings.picture, func(v): Settings.picture = v)
	var last := [["SHOW THE CONTROLS", _go.bind(Page.CONTROLS)], ["BACK", back]]
	if Tablet.on and _under == Page.HOME:      # the speed test sits with what it measures
		last.insert(1, ["SPEED TEST", main._speed_test])
	_buttons(last)


const KEYS := [["", "Controller", "Keyboard and mouse"], ["Move", "Left stick", "W A S D"], ["Aim", "Right stick", "Mouse"],
	["Right side", "RT", "Left button"], ["Left side", "LT", "Right button"], ["Reload", "X", "R"], ["Jump", "A", "Space"],
	["Sprint", "Click the left stick", "Hold Shift"], ["Dodge left, right", "LB, RB", "Q, E"], ["Crouch, stand up", "B", "C"],
	["Pause", "START", "Esc"], ["Full screen", "", "F11"]]
const TOUCHES := [["", "Touch", "Controller"], ["Move", "Left thumb", "Left stick"], ["Sprint", "Push the left thumb further", "Click the left stick"],
	["Aim", "Drag the right thumb", "Right stick"], ["Right side", "Right big button", "RT"], ["Left side", "Left big button", "LT"], ["Reload", "RELOAD", "X"],
	["Jump", "JUMP", "A"], ["Dodge left, right", "DODGE arrows", "LB, RB"], ["Crouch, stand up", "CROUCH", "B"],
	["Pause", "Button by the clock", "START"]]

func _controls() -> void:
	_title("CONTROLS")
	var card := _card(_col, "", Color.WHITE)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 70)
	grid.add_theme_constant_override("v_separation", 12)
	card.add_child(grid)
	var rows := TOUCHES if Tablet.on else KEYS
	for r in rows.size():
		for c in 3:
			_label(grid, rows[r][c], 28, GOLD if r == 0 else PALE if c == 0 else Color.WHITE)
	_buttons([["BACK", back]])


## The challenges there are. One so far.
func _challenge() -> void:
	_title("THREE DECKS")
	var card := _card(_col, "", Color.WHITE)
	for line in ["Beat everything on a deck and its gate opens.", "Clearing a deck repairs half your health.", "Shut down? You start again at the last gate.",
			"On the landing pad waits WRECKER-01 and its booster hammer."]:
		_label(card, line, 28)
	if _people() == 2:
		_row(_col, "PLAYERS", "CHALLENGERS", ["1 PLAYER", "2 PLAYERS"], func(): return Settings.challengers - 1, func(v): Settings.challengers = v + 1)
	_buttons([["START", main.start.bind(main.Mode.CHALLENGE)], ["BACK", back]])


func _pause() -> void:
	_title(_said)
	_buttons([["CARRY ON", main.resume]])
	_buttons([["SETTINGS", _go.bind(Page.SETTINGS)]])
	_buttons([["MAIN MENU", main.show_menu]])


func _end() -> void:
	_title(_said)
	_buttons([["PLAY AGAIN", main.start.bind(main.mode)]])
	_buttons([["MAIN MENU", main.show_menu]])


# ---------- pieces of a screen ----------

func _title(white: String, gold := "") -> void:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 22)
	if page in [Page.PAUSE, Page.END]:
		line.alignment = BoxContainer.ALIGNMENT_CENTER
	_col.add_child(line)
	for w in [[white, Color.WHITE], [gold, GOLD]]:
		if w[0] != "":
			_label(line, w[0], 84 if page == Page.HOME else 66, w[1]).add_theme_font_override("font", _bold)


func _label(to: Node, words: String, font_size: int, colour := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = words
	l.mouse_filter = MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", colour)
	to.add_child(l)
	return l


func _style(colour: Color, border := Color("3d4f70"), thick := 2, across := 20.0, down := 10.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = colour
	s.border_color = border
	s.set_border_width_all(thick)
	s.set_corner_radius_all(9)
	s.content_margin_left = across
	s.content_margin_right = across
	s.content_margin_top = down
	s.content_margin_bottom = down
	return s


func _outline() -> StyleBoxFlat:
	var s := _style(Color.TRANSPARENT, GOLD, 5)
	s.draw_center = false
	s.set_expand_margin_all(2)
	return s


func _card(to: Node, heading: String, colour: Color) -> VBoxContainer:
	var card := PanelContainer.new()
	card.size_flags_horizontal = SIZE_EXPAND_FILL
	card.mouse_filter = MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", _style(CARD, Color("3d4f70"), 2, 24, 18))
	to.add_child(card)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 9)
	card.add_child(rows)
	if heading != "":
		_label(rows, heading, 30, colour).add_theme_font_override("font", _bold)
	return rows


func _button(to: Node, words: String, high: float, font_size: int, back_colour := CARD) -> Button:
	var b := Button.new()
	b.text = words
	b.custom_minimum_size = Vector2(0, high)
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", font_size)
	var plain := _style(back_colour, back_colour if back_colour == ROW else Color("3d4f70"))
	for look in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
		b.add_theme_stylebox_override(look, plain)
	b.add_theme_stylebox_override("focus", _outline())
	for look in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(look, Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.45))
	if not Tablet.on:
		b.gui_input.connect(_point.bind(b))
	to.add_child(b)
	return b


## One highlight, whether the mouse or a controller moves it. A mouse left lying still doesn't take it, nor one that
## has just been let go by a match, which jumps to the middle of the screen.
func _point(e: InputEvent, b: Control) -> void:
	if e is InputEventMouseMotion and e.relative != Vector2.ZERO and Time.get_ticks_msec() > _opened + 300 and not b.has_focus():
		b.grab_focus()


## How high a choice is: big enough for a finger where it is played by touch.
func _high() -> float:
	return 66.0 if _people() == 1 else 54.0


## A row of big buttons: [what it says, what it does].
func _buttons(them: Array) -> void:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 14)
	_col.add_child(line)
	var row := []
	for t in them:
		var b := _button(line, t[0], 72, 31)
		b.add_theme_font_override("font", _bold)
		b.pressed.connect(main.sound.play.bind("click"))
		b.pressed.connect(t[1], CONNECT_DEFERRED)
		row.append(b)
	stops.append(row)


## A way to play: a big button, with its choices under it.
func _way(words: String, about: String, go: Callable, against := false) -> void:
	var b := _button(_col, words, 88, 36)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_override("font", _bold)
	var l := _label(b, about, 24, PALE)
	l.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	l.offset_left = 22
	l.offset_top = -40
	l.offset_bottom = -9
	for look in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
		b.get_theme_stylebox(look).content_margin_bottom = 40       # room for the line under it
	b.pressed.connect(main.sound.play.bind("click"))
	b.pressed.connect(go, CONNECT_DEFERRED)
	stops.append([b])
	if against:
		var inset := MarginContainer.new()
		inset.add_theme_constant_override("margin_left", 28)
		_col.add_child(inset)
		var rows := VBoxContainer.new()
		rows.add_theme_constant_override("separation", 6)
		inset.add_child(rows)
		_row(rows, "AGAINST", words + " AGAINST", ["1 MECH", "2 MECHS", "3 MECHS"], func(): return Settings.opponents - 1, func(v): Settings.opponents = v + 1)
		_row(rows, "SKILL", words + " SKILL", Tuning.SKILLS.map(func(s): return s.name), func(): return Settings.skill, func(v): Settings.skill = v)


## A choice kept for each player; `list` gives the one in Settings that holds them.
func _choice(to: Node, words: String, key: String, names: Array, list: Callable, i: int) -> void:
	_row(to, words, key, names, func(): return int(list.call()[i]), func(v: int):
		list.call()[i] = bool(v) if list.call()[i] is bool else v)


## A choice: its name on the left and what is picked on the right. A press or the right arrow gives the next one, left the one before.
func _row(to: Node, words: String, key: String, names: Array, read: Callable, change: Callable) -> void:
	var b := _button(to, words, _high(), 25, ROW)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	for look in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(look, PALE)
	var picked := HBoxContainer.new()
	picked.mouse_filter = MOUSE_FILTER_IGNORE
	b.add_child(picked)
	picked.set_anchors_and_offsets_preset(PRESET_RIGHT_WIDE)
	picked.offset_left = -300
	picked.offset_right = -14
	_label(picked, "‹", 34).size_flags_vertical = SIZE_SHRINK_CENTER
	var value := _label(picked, "", 27)
	value.size_flags_horizontal = SIZE_EXPAND_FILL
	value.size_flags_vertical = SIZE_SHRINK_CENTER
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label(picked, "›", 34).size_flags_vertical = SIZE_SHRINK_CENTER
	_picker(b, key, value, names, read, change, Vector2(-330.0, -210.0))


## A place on a mech in the garage: the button that uses it in a match, its name, and what is on it in big letters.
func _slot(to: Node, badge: String, words: String, key: String, names: Array, list: Callable, i: int, colour := PALE) -> Button:
	var b := _button(to, "", SLOT, 25, CARD)
	var line := HBoxContainer.new()
	line.mouse_filter = MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation", 12)
	b.add_child(line)
	line.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	line.offset_left = 14
	line.offset_right = -12
	if badge != "" and main.pads.size() > 0:
		var chip := PanelContainer.new()
		chip.mouse_filter = MOUSE_FILTER_IGNORE
		chip.size_flags_vertical = SIZE_SHRINK_CENTER
		chip.add_theme_stylebox_override("panel", _style(GOLD, GOLD, 0, 11, 1))
		line.add_child(chip)
		_label(chip, badge, 25, Color("141b28")).add_theme_font_override("font", _bold)
	var both := VBoxContainer.new()
	both.mouse_filter = MOUSE_FILTER_IGNORE
	both.size_flags_horizontal = SIZE_EXPAND_FILL
	both.size_flags_vertical = SIZE_SHRINK_CENTER
	both.add_theme_constant_override("separation", -8)
	line.add_child(both)
	_label(both, words, 19, colour)
	var value := _label(both, "", 29)
	value.add_theme_font_override("font", _bold)
	if names.size() > 1:
		for arrow in ["‹", "›"]:
			_label(line, arrow, 40, PALE).size_flags_vertical = SIZE_SHRINK_CENTER
	_picker(b, key, value, names, func(): return int(list.call()[i]), func(v: int): list.call()[i] = v, Vector2(-90.0, -40.0))
	return b


## What makes a button a choice. A press or the right arrow gives the next one, left the one before; a tap or a click
## between `arrow` (counted from the button's right edge) is on its left arrow and goes back one.
func _picker(b: Button, key: String, value: Label, names: Array, read: Callable, change: Callable, arrow: Vector2) -> void:
	var step := func(way: int):
		change.call(wrapi(read.call() + way, 0, names.size()))
		Settings.write()
		_changed()
		main.sound.play("click")
	b.set_meta("say", func(): value.text = names[read.call()])
	b.set_meta("step", step)
	b.set_meta("value", value)      # the label, for the tests
	b.get_meta("say").call()
	b.pressed.connect(func():
		var x: float = b.get_meta("tapped", INF) - b.size.x
		b.set_meta("tapped", INF)
		step.call(-1 if x > arrow.x and x < arrow.y else 1))
	b.gui_input.connect(_sideways.bind(b, step))
	choices[key] = b
	stops.append([b])


## Left and right on a choice change it, once for each push of the stick.
func _sideways(e: InputEvent, b: Button, step: Callable) -> void:
	var way := 0
	if e is InputEventMouseButton:
		if e.pressed:
			b.set_meta("tapped", e.position.x)
		return
	if e is InputEventJoypadMotion:
		if e.axis != JOY_AXIS_LEFT_X:
			return
		if absf(e.axis_value) < 0.35:
			_stick_held = false
		elif absf(e.axis_value) > 0.6 and not _stick_held:
			_stick_held = true
			way = int(signf(e.axis_value))
	elif e.is_action_pressed("ui_right", true):
		way = 1
	elif e.is_action_pressed("ui_left", true):
		way = -1
	else:
		return
	b.accept_event()
	if way != 0:
		step.call(way)


## A choice changed: everything that shows it, and what is on the screen behind, follows.
func _changed() -> void:
	for b in choices.values():
		b.get_meta("say").call()
	main.use_settings()
	if _stage:
		_wear()
		_put_tags()


## A bar that fills up, as big as a choice: left and right (or dragging it) change it.
func _look_slider(to: Node, i: int) -> void:
	var s := HSlider.new()
	s.min_value = Tuning.LOOK_MIN
	s.max_value = Tuning.LOOK_MAX
	s.step = Tuning.LOOK_STEP
	s.value = Settings.look_speed[i]
	s.custom_minimum_size = Vector2(0, _high())
	for part in [["slider", ROW], ["grabber_area", Color("4a6494")], ["grabber_area_highlight", Color("4a6494")]]:
		s.add_theme_stylebox_override(part[0], _style(part[1], part[1], 0, 0, _high() / 2.0))
	var handle := GradientTexture2D.new()
	handle.gradient = Gradient.new()
	handle.gradient.colors = [Color("dfe6f2"), Color("dfe6f2")]
	handle.width = 8
	handle.height = int(_high())
	for icon in ["grabber", "grabber_highlight", "grabber_disabled"]:
		s.add_theme_icon_override(icon, handle)
	var words := _label(s, "LOOK SENSITIVITY", 25)
	words.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	words.offset_left = 20
	var value := _label(s, "", 27)
	value.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	value.offset_right = -20
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	for l: Label in [words, value]:
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var say := func(): value.text = "%d%%" % roundi(Settings.look_speed[i] * 100.0)
	say.call()
	s.value_changed.connect(func(v: float):
		Settings.look_speed[i] = v
		Settings.write()
		main.use_settings()
		main.sound.play("click")
		say.call())
	# the same outline as a highlighted button
	var ring := _outline()
	s.focus_entered.connect(s.queue_redraw)
	s.focus_exited.connect(s.queue_redraw)
	s.draw.connect(func():
		if s.has_focus():
			s.draw_style_box(ring, Rect2(Vector2.ZERO, s.size)))
	if not Tablet.on:
		s.gui_input.connect(_point.bind(s))
	to.add_child(s)
	stops.append([s])


## The strip along the bottom: what the buttons do, and which controllers were found.
func _hints() -> void:
	_strip = null
	var note: String = main.pad_note() if page in [Page.HOME, Page.SETTINGS, Page.PAUSE] else ""
	if Tablet.on and (page != Page.HOME or main.pads.is_empty()):
		return
	_strip = PanelContainer.new()
	_strip.mouse_filter = MOUSE_FILTER_IGNORE
	var s := _style(Color("0b1220d9"), Color.BLACK, 0, EDGE, 6)
	s.set_corner_radius_all(0)
	_strip.add_theme_stylebox_override("panel", s)
	_box.add_child(_strip)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 14)
	_strip.add_child(line)
	if main.pads.size() > 0:
		var keys := [["A", "choose"]]
		if page != Page.HOME and page != Page.END:
			keys.append(["B", "back"])
		for k in keys:
			var chip := PanelContainer.new()
			chip.size_flags_vertical = SIZE_SHRINK_CENTER
			chip.add_theme_stylebox_override("panel", _style(GOLD, GOLD, 0, 13, 0))
			line.add_child(chip)
			_label(chip, k[0], 25, Color("141b28")).add_theme_font_override("font", _bold)
			_label(line, k[1] + "   ", 25)
	var l := _label(line, note, 25, PALE)
	l.size_flags_horizontal = SIZE_EXPAND_FILL
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


## Tell each button what is above, below and beside it.
func _link() -> void:
	for i in stops.size():
		for j in stops[i].size():
			var b: Control = stops[i][j]
			var up: Array = stops[i - 1]                     # from the top round to the bottom
			var down: Array = stops[(i + 1) % stops.size()]
			b.focus_neighbor_top = b.get_path_to(up[mini(j, up.size() - 1)])
			b.focus_neighbor_bottom = b.get_path_to(down[mini(j, down.size() - 1)])
			b.focus_neighbor_left = b.get_path_to(stops[i][maxi(j - 1, 0)])
			b.focus_neighbor_right = b.get_path_to(stops[i][mini(j + 1, stops[i].size() - 1)])


# ---------- the mechs on the deck ----------

func _set_stage() -> void:
	var wanted := _under == Page.HOME and page != Page.END
	if not wanted:
		_drop_stage()
	elif not _stage:
		_stage = MenuStage.new()
		add_child(_stage)
		move_child(_stage, 0)
	if _stage:
		_stage.set_garage(page == Page.GARAGE)
		_wear()
		if page == Page.HOME:
			for i in _people():
				var tag := PanelContainer.new()
				tag.mouse_filter = MOUSE_FILTER_IGNORE
				tag.add_theme_stylebox_override("panel", _style(CARD, Color("3d4f70"), 2, 20, 8))
				_box.add_child(tag)
				var rows := VBoxContainer.new()
				rows.add_theme_constant_override("separation", -4)
				tag.add_child(rows)
				_label(rows, "PLAYER %d" % (i + 1), 22, PLAYERS[i])
				_tags.append([tag, _label(rows, "", 32), _label(rows, "", 23, PALE)])
			_put_tags()


func _drop_stage() -> void:
	if _stage:
		_stage.free()
		_stage = null


func _wear() -> void:
	_stage.show_mechs(range(_people()).map(func(i): return [Settings.mech[i], [Settings.left[i], Settings.right[i]], main.paint_of(i, _people() == 1)]))


func _put_tags() -> void:
	if not _stage:             # a match started before the new size was known
		return
	var k := _k()
	for i in _tags.size():
		var t: Array = _tags[i]
		t[1].text = Mech.KINDS[Settings.mech[i]].name
		t[2].text = Mech.PARTS[Settings.left[i]].capitalize() + " + " + Mech.PARTS[Settings.right[i]].capitalize()
		t[0].size = Vector2(280, 0)
		var at := _stage.feet(i) / k
		t[0].position = Vector2(clampf(at.x - 140.0, EDGE + COLUMN + 20.0, size.x / k - EDGE - 280.0), minf(at.y + 24.0, 1080.0 - HINT - 124.0))


# ---------- layout and buttons ----------

func _k() -> float:
	return maxf(size.y / 1080.0, 0.1)


func _layout() -> void:
	var k := _k()
	var wide := size.x / k
	_box.scale = Vector2(k, k)
	_box.size = Vector2(wide, 1080)
	var listed := page == Page.HOME
	_left_shade.visible = listed
	_left_shade.size = Vector2(1000.0 * k, size.y)
	_shade.visible = not listed and page != Page.GARAGE
	_shade.color = Color(0.04, 0.06, 0.11, 0.82)
	if not _col:
		return
	var w := COLUMN if listed else 620.0 if page in [Page.PAUSE, Page.END] else 1000.0 if page == Page.CHALLENGE else minf(wide - EDGE * 2.0, 1600.0)
	var tall := _col.get_combined_minimum_size()
	w = maxf(w, tall.x)
	_col.size = Vector2(w, 0)
	var y := 36.0 if not Tablet.on else 56.0
	_col.position = Vector2(EDGE, y) if listed else Vector2((wide - w) / 2.0, maxf((1080.0 - HINT - tall.y) / 2.0, y))
	if page == Page.GARAGE:        # BACK along the bottom, and each player's half above it
		_col.size.x = 300.0
		_col.position = Vector2((wide - 300.0) / 2.0, 1080.0 - HINT - tall.y - 10.0)
		if _split:
			_split.size = Vector2(5, _col.position.y - 8.0)
			_split.position = Vector2(wide / 2.0 - 2.5, 0)
		_put_bays.call_deferred()      # the picture behind gets its new size first
	if _strip:
		_strip.position = Vector2(0, 1080.0 - HINT)
		_strip.size = Vector2(wide, HINT)
	if _stage and not _tags.is_empty():
		_put_tags.call_deferred()      # the picture behind gets its new size first


func _input(e: InputEvent) -> void:
	if not visible:
		return
	# when B is let go, so that going back to the fight with it doesn't also crouch
	if e is InputEventJoypadButton and e.button_index == JOY_BUTTON_B:
		get_viewport().set_input_as_handled()
		if e.pressed:
			_b_held = true
		elif _b_held:
			_b_held = false
			back()
	elif e is InputEventKey and e.keycode == KEY_ESCAPE and e.pressed and not e.echo:
		get_viewport().set_input_as_handled()
		back()
