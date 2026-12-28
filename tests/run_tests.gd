extends SceneTree
## Plays the game with made-up button presses and checks the rules. Never touches saves
## (there are none yet). Run it with:
##   godot --headless --path . --fixed-fps 60 --quit-after 20000 -s tests/run_tests.gd

var main: Node
var fails := 0
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
	print(("ok    " if ok else "FAIL  ") + what)


func secs(t: float) -> void:
	for i in int(t * 120.0):
		await physics_frame


func begin(solo: bool) -> void:
	main.start(solo)
	for m in main.mechs:
		m.input.scripted = true
	await secs(Tuning.COUNTDOWN + 0.2)


## Put a mech somewhere, looking at a spot, with the crosshair on it.
func place(m: Mech, at: Vector3, target: Vector3) -> void:
	m.reset(at, target)
	m.can_act = true


func axis(pad: int, which: JoyAxis, value: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.device = pad
	e.axis = which
	e.axis_value = value
	Input.parse_input_event(e)


func button(pad: int, which: JoyButton, down: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.device = pad
	e.button_index = which
	e.pressed = down
	Input.parse_input_event(e)


func _run() -> void:
	Settings.path = "user://test_settings.cfg"       # never the real one
	DirAccess.remove_absolute(Settings.path)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	check(main.state == main.State.MENU, "starts on the menu")

	main.start(false)
	for m in main.mechs:
		m.input.scripted = true
	var a: Mech = main.mechs[0]
	var b: Mech = main.mechs[1]
	check(main.views.size() == 2, "2 players: two views")
	check(main.views[0].size == main.views[1].size and main.views[1].position.x > main.views[0].size.x, "the views are the same size, side by side")
	var eye := a.camera_transform()
	var ahead := eye.basis.inverse() * (b.position + Mech.CHEST - eye.origin)
	check(absf(ahead.x) < 0.2 and absf(ahead.y) < 0.2, "each round starts with the crosshair on the other mech")
	a.input.move = Vector2(0, 1)
	await secs(1.0)
	check(a.position.distance_to(Arena.SPAWNS[0]) < 0.3, "no moving during the countdown")
	a.input.move = Vector2.ZERO
	await secs(2.3)
	check(main.state == main.State.FIGHT, "the fight starts after the countdown")

	# moving and jumping
	place(a, Vector3(30, 0, 30), Vector3(30, 3, 0))
	a.input.move = Vector2(0, 1)
	await secs(1.0)
	a.input.move = Vector2.ZERO
	check(a.position.z < 24.0 and absf(a.position.x - 30.0) < 2.0, "pushing forward walks the way it looks (%.1f m)" % (30.0 - a.position.z))
	await secs(0.5)
	a.input.jump = true
	await physics_frame
	await physics_frame
	a.input.jump = false
	var top := 0.0
	var air := 0.0
	var dip := 0.0
	for i in 150:
		await physics_frame
		top = maxf(top, a.position.y)
		air += 0.0 if a.is_on_floor() else 1.0 / 120.0
		dip = maxf(dip, a._landed)
	check(top > 2.4 and top < 3.7, "a jump clears a 2 m barrier but not a container (%.1f m)" % top)
	check(air > 0.4 and air < 0.8, "it is quick, not floaty (%.2f s in the air)" % air)
	check(a.is_on_floor() and dip > 0.8, "it lands hard")
	check(a._landed == 0.0 and absf(a._crouch) < 0.01, "and stands up straight again")
	a.input.move = Vector2(1, 0)
	await secs(4.0)
	a.input.move = Vector2.ZERO
	check(absf(a.position.x) < Arena.HALF.x and absf(a.position.z) < Arena.HALF.y, "the wall keeps mechs in")

	# shots go where the crosshair points, at several distances and heights
	for d in [6.0, 12.0, 25.0, 45.0]:
		place(b, Vector3(30, 0, -20), Vector3(30, 0, 30))
		place(a, Vector3(30, 0, -20 + d), b.global_position + Mech.CHEST)
		a.input.used_mouse = true        # no aim help
		await secs(0.1)
		a.input.fire = true
		await secs(0.05)
		a.input.fire = false
		await secs(1.2)
		check(is_equal_approx(b.health, Tuning.HEALTH - Tuning.SHOT_DAMAGE), "a shot hits from %d m" % d)
	# missing on purpose
	place(b, Vector3(30, 0, -20), Vector3(30, 0, 30))
	place(a, Vector3(30, 0, 5), Vector3(26, 3, -20))
	a.input.used_mouse = false
	await secs(0.1)
	a.input.fire = true
	await secs(0.05)
	a.input.fire = false
	await secs(1.2)
	check(b.health == Tuning.HEALTH, "aiming 4 m to the side misses, even with aim help")
	# a side-step dodges a shot, even with aim help
	place(a, Vector3(30, 0, 8), b.global_position + Mech.CHEST)
	await secs(0.1)
	b.input.move = Vector2(1, 0)
	a.input.fire = true
	await secs(0.05)
	a.input.fire = false
	await secs(1.0)
	b.input.move = Vector2.ZERO
	check(b.health == Tuning.HEALTH, "side-stepping dodges a shot from 28 m")

	# cover: a tall block stops shots, a low one is fired over
	place(b, Vector3(-14, 0, -20), Vector3(-14, 0, 0))
	place(a, Vector3(-14, 0, 2), b.global_position + Mech.CHEST)
	await secs(0.1)
	check(a.blocked != null or not a.on_target, "the crosshair knows the tall cover is in the way")
	a.input.fire = true
	await secs(1.0)
	a.input.fire = false
	await secs(0.5)
	check(b.health == Tuning.HEALTH, "tall cover stops shots")
	place(b, Vector3(8, 0, -9), Vector3(8, 0, 20))
	place(a, Vector3(8, 0, 6), b.global_position + Mech.CHEST)
	await secs(0.1)
	a.input.fire = true
	await secs(0.05)
	a.input.fire = false
	await secs(0.8)
	check(b.health < Tuning.HEALTH, "a low barrier is fired over")
	# cover behind a mech turns see-through on its own half only
	place(a, Vector3(-14, 0, -14.5), Vector3(-14, 3, -40))
	await secs(0.1)
	var ghosts := func(pid: int) -> int:
		return main.arena._ghost.values().filter(func(g): return g.layers & Arena.ghost_bit(pid)).size()
	check(ghosts.call(0) > 0 and ghosts.call(1) == 0, "cover hiding a mech is see-through for that player only")

	# heat
	place(a, Vector3(30, 0, 30), Vector3(30, 3, 41))
	a.input.fire = true
	await secs(4.0)
	check(a.overheat_left > 0.0, "holding fire overheats the gun")
	a.input.fire = false
	await secs(2.5)
	check(a.overheat_left <= 0.0 and a.heat < 5.0, "it cools down again")

	# a knock-out wins the round, two rounds win the match
	place(b, Vector3(30, 0, -20), Vector3(30, 0, 30))
	place(a, Vector3(30, 0, -5), b.global_position + Mech.CHEST)
	a.input.fire = true
	b.input.move = Vector2(0, 0)
	var began: float = main.time_left
	while main.state == main.State.FIGHT and main.time_left > 1.0:
		await physics_frame
	a.input.fire = false
	print("      knock-out with every shot landing took %.1f s" % (began - main.time_left))
	check(main.wins == [1, 0] and not b.alive, "a knock-out wins the round")
	await secs(Tuning.ROUND_END_TIME + 0.2)
	check(main.state == main.State.COUNTDOWN and b.alive and b.health == Tuning.HEALTH, "the next round starts fresh")
	await secs(Tuning.COUNTDOWN + 0.2)
	b.take_hit(10.0, a)
	main.time_left = 0.05
	await secs(0.3)
	check(main.wins == [2, 0], "on time out, the mech with more health wins")
	await secs(Tuning.ROUND_END_TIME + 0.2)
	check(main.state == main.State.MATCH_END, "two rounds win the match")

	var heard: Dictionary = main.sound.played
	for s in ["jump", "land", "step", "shot", "hit", "hit_cover", "too_hot", "knock_out", "count", "go", "round_won"]:
		check(heard.get(s, 0) > 0, "sound played: %s (%d times)" % [s, heard.get(s, 0)])
	# 9 m walked in a second is about three footsteps
	main.show_menu()
	await begin(false)
	place(main.mechs[0], Vector3(30, 0, 30), Vector3(30, 3, 0))
	main.sound.played.clear()
	main.mechs[0].input.move = Vector2(0, 1)
	await secs(2.0)
	main.mechs[0].input.move = Vector2.ZERO
	var steps: int = main.sound.played.get("step", 0)
	check(steps >= 5 and steps <= 8, "footsteps match the legs (%d in 2 s)" % steps)

	# draw
	await begin(false)
	main.time_left = 0.05
	await secs(0.3)
	check(main.state == main.State.ROUND_END and main.wins == [0, 0], "equal health is a draw and nobody scores")

	# controllers
	main.show_menu()
	main.pads = [3, 5]
	main._order = [3, 5]
	main.start(false)
	check(main.mechs[0].input.pad == 3 and main.mechs[1].input.pad == 5, "two controllers: one each")
	main._on_pad(5, false)
	check(main.paused and main.mechs[1].input.pad == -1, "a controller switching off pauses the game")
	main._on_pad(5, true)
	check(main.mechs[1].input.pad == 5 and main.mechs[0].input.pad == 3, "it goes back to the same player")
	main._on_pad(3, false)
	main._on_pad(3, true)
	check(main.pads == [3, 5], "a controller that sleeps and wakes keeps its place")
	main.resume()

	# real controller events reach the right mech
	await secs(Tuning.COUNTDOWN + 0.2)
	var was: float = main.mechs[1].yaw
	axis(5, JOY_AXIS_LEFT_Y, -1.0)
	axis(5, JOY_AXIS_RIGHT_X, 1.0)
	axis(5, JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await secs(0.5)
	check(main.mechs[1].velocity.length() > 5.0 and main.mechs[0].velocity.length() < 0.1, "left stick walks player 2 only")
	check(angle_difference(deg_to_rad(was), deg_to_rad(main.mechs[1].yaw)) < -0.5, "right stick to the right turns right")
	axis(5, JOY_AXIS_RIGHT_X, 0.0)
	axis(5, JOY_AXIS_RIGHT_Y, -1.0)
	var tilt: float = main.mechs[1].pitch
	await secs(0.1)
	check(main.mechs[1].pitch < tilt, "inverted: stick up looks down")
	main._flip_invert(1)
	tilt = main.mechs[1].pitch
	await secs(0.1)
	check(main.mechs[1].pitch > tilt, "normal: stick up looks up")
	axis(5, JOY_AXIS_RIGHT_Y, 0.0)
	Settings.read()
	check(Settings.invert_y == [true, false], "each player's choice is remembered")
	check(main.shots.live_count() > 0 and main.mechs[0].heat == 0.0, "RT fires")
	for x in [JOY_AXIS_LEFT_Y, JOY_AXIS_RIGHT_X, JOY_AXIS_TRIGGER_RIGHT]:
		axis(5, x, 0.0)
	await secs(0.5)
	button(3, JOY_BUTTON_A, true)
	await secs(0.15)
	check(main.mechs[0].velocity.y > 1.0, "A jumps")
	button(3, JOY_BUTTON_A, false)
	button(3, JOY_BUTTON_START, true)
	await process_frame
	await process_frame
	check(main.paused, "START pauses")
	button(3, JOY_BUTTON_START, false)
	button(3, JOY_BUTTON_A, true)
	await process_frame
	button(3, JOY_BUTTON_A, false)
	await process_frame
	await process_frame
	check(not main.paused, "A presses CARRY ON")

	main.pads = [4]
	main.start(false)
	check(main.mechs[0].input.pad == -1 and main.mechs[0].input.keyboard and main.mechs[1].input.pad == 4, "one controller: player 2 has it, player 1 the keyboard")

	# practice
	main.pads = []
	await begin(true)
	check(main.views.size() == 1 and main.mechs[0].cam == Tuning.CAM_SOLO, "practice: one full-screen view, camera further back")
	var t: Mech = main.mechs[1]
	t.take_hit(999.0, main.mechs[0])
	await secs(1.0)
	check(not t.alive and main.state == main.State.FIGHT, "a target falls over")
	await secs(Tuning.TARGET_RESPAWN)
	check(t.alive, "and comes back")
	main.pause()
	check(paused, "pause stops the game")
	# sound
	main.sound.played.clear()
	main.sound.listeners = [main.mechs[0]]
	main.sound.play_at("land", main.mechs[0].global_position + Vector3(500, 0, 0))
	check(main.sound.played.is_empty(), "a sound very far away is not played")
	Settings.volume = 2
	main._next_volume()
	check(AudioServer.is_bus_mute(0), "SOUND: OFF is silent")
	Settings.read()
	check(Settings.volume == 3, "the sound setting is remembered")
	main._next_volume()
	check(not AudioServer.is_bus_mute(0), "and it comes back on")
	main.show_menu()
	check(not paused and main.mechs.is_empty(), "back to the menu")
	print("%d of %d checks passed" % [checks - fails, checks])
	quit(1 if fails else 0)
