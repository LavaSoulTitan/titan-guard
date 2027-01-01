extends SceneTree
## Checks the home screen and the other screens with buttons, on the PC and on the tablet:
##   godot --headless --path . --fixed-fps 60 --quit-after 9000 -s tests/run_menu_tests.gd

var main: Node
var menu: Menu
var fails := 0
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	checks += 1
	fails += int(not ok)
	print(("ok    " if ok else "FAIL  ") + what)


func frames(n: int) -> void:
	for i in n:
		await process_frame


## A button of the first controller, pressed and let go.
func press(which: JoyButton) -> void:
	for down in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = which
		e.pressed = down
		Input.parse_input_event(e)
		await frames(2)


func stick(x: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = JOY_AXIS_LEFT_X
	e.axis_value = x
	Input.parse_input_event(e)
	await frames(1)


## A click or a tap: x is counted from the right edge of the button, in the menu's own units.
func click(b: Control, from_right: float) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = b.get_global_transform() * Vector2(b.size.x - from_right, b.size.y / 2.0)
		e.global_position = e.position
		e.pressed = down
		root.push_input(e, true)
		await frames(1)


func says(key: String) -> String:
	return menu.choices[key].get_meta("value").text


func lit() -> String:
	var b := root.gui_get_focus_owner()
	return b.text if b is Button else "a slider" if b else "nothing"


func words() -> Array:
	return menu.find_children("*", "Button", true, false).map(func(b): return b.text)


## Everything fits above the strip along the bottom, and inside the screen.
func fits(what: String) -> void:
	await frames(2)
	var end := menu._col.position.y + menu._col.size.y
	var wide := menu._col.position.x + menu._col.size.x
	check(end <= 1080.0 - Menu.HINT and menu._col.position.y >= 0.0 and wide <= menu._box.size.x, "%s fits (%d of %d high)" % [what, end, 1080 - Menu.HINT])


func begin(tablet: bool) -> void:
	Tablet.on = tablet
	Settings.read()
	root.size = Vector2i(1920, 1200 if tablet else 1080)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	menu = main.menu
	await frames(2)


func pc() -> void:
	await begin(false)
	main.pads = [0, 1]
	main.show_menu()
	await fits("the home screen")
	check(words().filter(func(w): return w in ["2 PLAYERS", "TEAM", "1 PLAYER", "PRACTICE", "GARAGE", "SETTINGS", "QUIT"]).size() == 7, "the home screen has every way to play, the garage and the settings")
	check(lit() == "2 PLAYERS", "the first one is highlighted")
	check(menu._stage.models.size() == 2 and menu._tags.size() == 2, "both players' mechs stand behind it")

	# the controller: up, down, left, right, A and B
	await press(JOY_BUTTON_DPAD_DOWN)
	await press(JOY_BUTTON_DPAD_DOWN)
	check(lit() == "AGAINST", "down goes to TEAM and then to what it is against")
	await press(JOY_BUTTON_DPAD_RIGHT)
	check(Settings.opponents == 2 and says("TEAM AGAINST") == "2 MECHS" and says("1 PLAYER AGAINST") == "2 MECHS" and lit() == "AGAINST", "right gives one more, for TEAM and 1 PLAYER alike")
	await press(JOY_BUTTON_DPAD_LEFT)
	await press(JOY_BUTTON_DPAD_LEFT)
	check(Settings.opponents == 3, "left goes back, and from the first round to the last")
	for x in [0.5, 0.8, 0.9, 1.0]:
		await stick(x)
	check(Settings.opponents == 1, "a push of the stick is one step, however many times it reports")
	await stick(0.0)
	await stick(1.0)
	await stick(0.0)
	Settings.opponents = 1
	Settings.read()
	check(Settings.opponents == 2, "the choice is remembered")
	var seen := []
	for i in menu.stops.size():
		seen.append(root.gui_get_focus_owner())
		await press(JOY_BUTTON_DPAD_DOWN)
	check(menu.stops.all(func(s): return s[0] in seen) and lit() == "AGAINST", "down goes round every row and back to where it started")
	await press(JOY_BUTTON_B)
	check(menu.page == Menu.Page.HOME, "B does nothing on the home screen")

	# the garage: pick a mech and what it carries, and see it
	menu.stops[-1][0].grab_focus()
	await press(JOY_BUTTON_A)
	check(menu.page == Menu.Page.GARAGE and says("P1 MECH") == "RUSTBACK" and says("P2 LEFT") == "ROCKETS", "A opens the garage")
	await fits("the garage")
	var bays: Array = menu._bays
	var half: float = menu._box.size.x / 2.0
	check(bays.size() == 2 and says("P1 MECH") == "RUSTBACK" and menu._tags.is_empty(), "each player has a half of the garage, with the mech's name above it")
	var fit := true
	var stand := true
	var beside := true
	var stood := []
	for i in 2:
		var bay: Dictionary = bays[i]
		var feet: Vector2 = menu._stage.feet(i) / menu._k()
		stood.append(feet)
		for b: Control in bay.values():
			fit = fit and b.position.x >= half * i and b.position.x + b.size.x <= half * (i + 1) and b.position.y >= 0.0 and b.position.y + b.size.y <= menu._col.position.y
		for a: Control in bay.values():
			for b: Control in bay.values():
				fit = fit and (a == b or not a.get_rect().intersects(b.get_rect()))
		# the mech's right is on our left; the name is above it and the back below
		beside = beside and bay.right.position.x + bay.right.size.x < feet.x - 150.0 and bay.left.position.x > feet.x + 150.0
		beside = beside and bay.mech.position.y < bay.left.position.y and bay.back.position.y > feet.y and absf(bay.back.position.x + bay.back.size.x / 2.0 - feet.x) < 5.0
		stand = stand and feet.x > half * i + 200.0 and feet.x < half * (i + 1) - 200.0 and feet.y > 300.0 and feet.y < menu._col.position.y
	check(fit, "each player's selectors fit in their half, above DONE, and none covers another")
	check(beside, "each selector is beside its part: the sides at the hips clear of the body, the back under the feet")
	check(stand, "each mech stands in its player's half")
	var st: MenuStage = menu._stage
	var turns: Array = st.models.map(func(m): return wrapf(m.rotation.y - atan2(MenuStage.GARAGE_EYE.x - m.position.x, MenuStage.GARAGE_EYE.z - m.position.z), 0.0, TAU))
	check(absf(stood[0].x - half * 0.5) < 60.0 and absf(stood[1].x - half * 1.5) < 60.0 and absf(turns[0] - turns[1]) < 0.001, "each mech is in the middle of its bay, and both are seen from the same angle")
	check(st._bay != null and not st._arena.visible and st.camera.environment == st._bay.env and st._bay.env.volumetric_fog_enabled, "on PC they stand in the hangar, with haze in its lamps")
	await press(JOY_BUTTON_A)
	bays[0].back.grab_focus()
	await frames(90)
	var shown: float = wrapf(st.models[0].rotation.y - atan2(MenuStage.GARAGE_EYE.x - st.models[0].position.x, MenuStage.GARAGE_EYE.z - st.models[0].position.z), 0.0, TAU)
	check(absf(angle_difference(shown, turns[0] + deg_to_rad(MenuStage.GARAGE_BACK))) < 0.05, "on BACK the mech turns round to show its back")
	bays[0].mech.grab_focus()
	await frames(90)
	check(absf(angle_difference(st.models[0].rotation.y, st._facing(st.models[0], 0))) < 0.05 and not st._backs[0], "and turns to the front again afterwards")
	check(Settings.mech == [1, 0] and says("P1 MECH") == "TANKER" and menu._stage.models[0].get_child(0) is TankerModel, "a press picks Tanker, and it stands on the deck at once")
	menu.choices["P2 LEFT"].pressed.emit()
	check(Settings.left == [0, 1] and menu._stage.models[1].get_child(0).hammer != null and says("P2 LEFT") == "HAMMER", "player 2 gets the hammer")
	menu.choices["P1 RIGHT"].pressed.emit()
	check(Settings.right == [0, 3] and menu._stage.models[0].get_child(0).mounts[1] != null and says("P1 RIGHT") == "ROCKETS", "RIGHT SIDE changes what the right side carries: player 1 gets a second rocket pod")
	check(says("P1 BACK") == "EMPTY", "BACK is there, with nothing to put on it yet")
	menu.choices["P2 MECH"].pressed.emit()
	check(menu._stage._worn[0][2] != menu._stage._worn[1][2], "the same mech for both: player 2's is another colour")
	Settings.mech = [0, 0]
	Settings.left = [0, 0]
	Settings.right = [3, 3]
	Settings.read()
	check(Settings.mech == [1, 1] and Settings.left == [0, 1] and Settings.right == [0, 3], "the picks are remembered")
	Settings.right = [3, 3]
	Settings.write()
	await press(JOY_BUTTON_B)
	check(menu.page == Menu.Page.HOME and lit() == "GARAGE", "B goes back, to where you were")
	check(menu._stage._arena.visible and menu._stage.camera.environment == null, "and the deck is behind the home screen again")

	# the settings
	menu._go(Menu.Page.SETTINGS)
	await fits("the settings screen")
	check(menu.find_children("*", "HSlider", true, false).size() == 2, "a look sensitivity slider each")
	var aim: Button = menu.choices["P1 AIM"]
	check(says("P1 AIM") == "INVERTED", "up/down aim starts inverted")
	await click(aim, 30.0)
	check(Settings.invert_y == [false, true] and says("P1 AIM") == "NORMAL", "a click changes it, for that player only")
	var volume: Button = menu.choices["SOUND"]
	await click(volume, 280.0)
	check(says("SOUND") == "OFF" and AudioServer.is_bus_mute(0), "a click on the left arrow goes back one: from LOUD round to OFF")
	await click(volume, 100.0)
	check(says("SOUND") == "LOUD" and not AudioServer.is_bus_mute(0), "and anywhere else on to the next")
	var seen_effects := []
	for i in 3:
		seen_effects.append(says("EFFECTS"))
		menu.choices["EFFECTS"].pressed.emit()
	check(seen_effects == ["MAX", "LOW", "FULL"], "EFFECTS goes round LOW, FULL and MAX")
	menu._go(Menu.Page.CONTROLS)
	await fits("the controls")
	await press(JOY_BUTTON_B)
	await press(JOY_BUTTON_B)
	check(menu.page == Menu.Page.HOME, "B goes back one screen at a time")

	# a match
	menu.stops[0][0].grab_focus()
	await press(JOY_BUTTON_A)
	check(main.state == main.State.COUNTDOWN and main.mode == main.Mode.VERSUS and not menu.visible and menu._stage == null, "A on 2 PLAYERS starts it, and the menu's deck is gone")
	main.pause()
	await fits("the pause screen")
	check(lit() == "CARRY ON" and menu._stage == null, "the pause screen shows the match behind it")
	menu._go(Menu.Page.SETTINGS)
	menu.choices["P2 AIM"].pressed.emit()
	check(not main.mechs[1].input.invert_y, "a setting changed in a paused match is used at once")
	await press(JOY_BUTTON_B)
	check(menu.page == Menu.Page.PAUSE and lit() == "CARRY ON" and paused, "B goes back to the pause screen")
	var b := InputEventJoypadButton.new()
	b.button_index = JOY_BUTTON_B
	Input.parse_input_event(b)
	await frames(2)
	check(paused, "a B held since the fight doesn't close it when it is let go")
	await press(JOY_BUTTON_B)
	check(not paused and not menu.visible and main.state == main.State.COUNTDOWN, "B carries on with the match")
	main.start(main.Mode.COMPUTER)
	main.pause()
	menu._go(Menu.Page.SETTINGS)
	check(menu.find_children("*", "HSlider", true, false).size() == 1, "one player's match has only that player's settings")
	main.show_menu()
	main.start(main.Mode.VERSUS)
	main.wins = [2, 0]
	main._end_match()
	await fits("the end of a match")
	check(lit() == "PLAY AGAIN" and menu._said == "PLAYER 1 WINS THE MATCH!", "the end of a match says who won")
	await press(JOY_BUTTON_A)
	check(main.state == main.State.COUNTDOWN and main.mode == main.Mode.VERSUS, "and PLAY AGAIN plays the same again")
	main.show_menu()
	check(menu._stage != null and main.mechs.is_empty(), "back to the home screen")
	main.free()


func tablet() -> void:
	await begin(true)
	await fits("the tablet's home screen")
	check(lit() == "1 PLAYER" and not "2 PLAYERS" in words() and not "TEAM" in words(), "the tablet starts on 1 PLAYER, with no ways to play for two")
	check(menu._stage.models.size() == 1, "one mech stands behind it")
	check(menu.stops.all(func(s): return s[0].size.y >= 66.0), "every button is big enough for a finger")
	await frames(5)
	check(menu._stage._view.render_target_update_mode == SubViewport.UPDATE_DISABLED, "the picture behind is drawn only when something changes")
	await click(menu.choices["1 PLAYER SKILL"], 100.0)
	check(says("1 PLAYER SKILL") == Tuning.SKILLS[(1) % Tuning.SKILLS.size()].name, "a tap changes the skill")
	menu._go(Menu.Page.GARAGE)
	await fits("the tablet's garage")
	check(not menu.choices.has("P2 MECH") and menu._bays.size() == 1 and absf(menu._stage.feet(0).x - menu.size.x / 2.0) < 40.0
		and menu._bays[0].left.position.x > menu._stage.feet(0).x / menu._k(), "one player picks in the garage: the mech in the middle, its selectors round it")
	var air: Environment = menu._stage._bay.env
	check(menu._stage.camera.environment == air and not (air.volumetric_fog_enabled or air.ssao_enabled or air.glow_enabled or air.ssr_enabled), "the tablet's garage is the plain studio, with nothing that costs it speed")
	menu._go(Menu.Page.SETTINGS)
	await fits("the tablet's settings")
	check(menu.choices.has("PICTURE") and "SPEED TEST" in words(), "with PICTURE and the speed test")
	var most := []
	for i in 2:
		most.append(says("EFFECTS"))
		menu.choices["EFFECTS"].pressed.emit()
	check(most == ["LOW", "FULL"] and says("EFFECTS") == "LOW", "and never MAX")
	menu._go(Menu.Page.CONTROLS)
	await fits("the tablet's controls")
	main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(menu.page == Menu.Page.SETTINGS, "the tablet's Back button goes back")
	main.show_menu()
	main._on_pad(0, true)
	main._on_pad(1, true)
	await fits("the tablet's home screen with controllers")
	check(not "2 PLAYERS" in words() and menu._stage.models.size() == 1 and menu._strip != null, "two controllers don't bring a second player")
	menu._go(Menu.Page.SETTINGS)
	main._on_pad(1, false)
	check(menu.page == Menu.Page.SETTINGS and menu.find_children("*", "HSlider", true, false).size() == 1, "a controller switched off: still the same screen")
	main.free()


func _run() -> void:
	Settings.path = "user://test_menu_%d.cfg" % OS.get_process_id()
	DirAccess.remove_absolute(Settings.path)
	await pc()
	DirAccess.remove_absolute(Settings.path)
	await tablet()
	DirAccess.remove_absolute(Settings.path)
	print("%d of %d checks passed" % [checks - fails, checks])
	quit(1 if fails else 0)
