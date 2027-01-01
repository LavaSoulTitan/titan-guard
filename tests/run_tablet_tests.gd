extends SceneTree
## Checks what is different on the tablet: godot --headless --path . --fixed-fps 60 --quit-after 9000 -s tests/run_tablet_tests.gd

var main: Node
var touch: TouchControls
var failed := 0
var passed := 0


func check(ok: bool, what: String) -> void:
	passed += int(ok)
	failed += int(not ok)
	print("ok    " if ok else "FAIL  ", what)


func secs(t: float) -> void:
	for i in int(t * 120.0):
		await physics_frame


## Where a button is, on a screen 1080 high.
func button(what: String) -> Vector2:
	return TouchControls.BUTTONS[what][0] + Vector2(touch.size.x / touch._k(), 0)


func finger(i: int, at: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = at * touch._k()
	e.pressed = down
	root.push_input(e, true)


func slide(i: int, at: Vector2, by: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = i
	e.position = at * touch._k()
	e.relative = by * touch._k()
	root.push_input(e, true)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	Settings.path = "user://test_settings_%d.cfg" % OS.get_process_id()
	DirAccess.remove_absolute(Settings.path)
	Tablet.on = true
	root.size = Vector2i(1920, 1200)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	touch = main._touch
	check(not touch.visible, "no touch controls on the menu")
	main.start(main.Mode.PRACTICE)
	await secs(3.3)
	check(main.state == main.State.FIGHT and touch.visible, "touch controls while playing")
	check(touch.size.is_equal_approx(main._split.size) and touch.size.y > 100.0, "they fill the screen")
	var a: Mech = main.mechs[0]

	var z := a.position.z
	var stick := Vector2(300, 700)
	finger(0, stick, true)
	slide(0, stick + Vector2(0, -115), Vector2(0, -115))
	await secs(0.8)
	check(a.position.z < z - 4.0 and not a.sprinting, "left thumb up walks forward")
	slide(0, stick + Vector2(0, -230), Vector2(0, -115))
	await secs(0.3)
	check(a.sprinting, "further up sprints")

	# with the left thumb still down, the right one fires and aims from the same button
	var yaw := a.yaw
	var pitch := a.pitch
	finger(1, button("FIRE"), true)
	slide(1, button("FIRE") + Vector2(60, 0), Vector2(60, 0))
	await secs(0.2)
	check(main.shots.live_count() > 0 or a.ammo < Tuning.MAGAZINE, "holding FIRE shoots")
	check(a.yaw < yaw - 3.0, "and dragging right from it turns right")
	check(touch.move.y > 0.9, "while the stick keeps going")
	Settings.invert_y[0] = false
	a.input.invert_y = false
	slide(1, button("FIRE"), Vector2(0, -60))
	await secs(0.1)
	check(a.pitch > pitch + 2.0, "dragging up looks up when it isn't inverted")
	yaw = a.yaw
	slide(1, button("FIRE"), Vector2(60, 0))
	await secs(0.1)
	var full := wrapf(yaw - a.yaw, -180.0, 180.0)
	Settings.look_speed[0] = 0.5
	main.use_settings()
	yaw = a.yaw
	slide(1, button("FIRE"), Vector2(60, 0))
	await secs(0.1)
	check(full > 3.0 and absf(wrapf(yaw - a.yaw, -180.0, 180.0) - full * 0.5) < full * 0.2, "LOOK SENSITIVITY at 50% halves how far a drag turns")
	Settings.look_speed[0] = 1.0
	main.use_settings()
	finger(1, button("FIRE"), false)
	finger(0, stick, false)
	await secs(0.5)
	check(a.input.move == Vector2.ZERO and not a.input.fire, "letting go stops both")
	yaw = a.yaw
	var shots_left := a.ammo
	finger(1, button("ROCKET"), true)
	slide(1, button("ROCKET") + Vector2(60, 0), Vector2(60, 0))
	await secs(0.2)
	finger(1, button("ROCKET"), false)
	check(a.rockets == Tuning.ROCKET_PACK - 1 and a.ammo == shots_left and a.yaw < yaw - 3.0, "ROCKET fires the left side, and can be dragged to aim too")
	check(Settings.effects == 0 and Blasts.LEVELS[0].name == "LOW", "the tablet starts with EFFECTS: LOW")
	Settings.effects = Blasts.LEVELS.size() - 1
	Settings.write()
	Settings.read()
	var capped := Settings.effects
	Settings.effects = (Settings.effects + 1) % Blasts.choices()
	var after := Settings.effects
	Settings.effects = (Settings.effects + 1) % Blasts.choices()
	check(main.blasts.real == null and capped == 1 and after == 0 and Settings.effects == 1 and not main.blasts.real_now(), "EFFECTS: MAX is never made or offered on the tablet, even if the settings file asks for it")
	Settings.effects = 0
	Settings.write()
	await secs(1.0)

	finger(0, button("JUMP"), true)
	finger(0, button("JUMP"), false)
	await secs(0.3)
	check(not a.is_on_floor(), "a tap shorter than a tick still jumps")
	await secs(1.5)
	finger(0, button("CROUCH"), true)
	finger(0, button("CROUCH"), false)
	await secs(0.2)
	check(a.ducking, "CROUCH crouches")
	a.ammo = 3
	finger(0, button("RELOAD"), true)
	finger(0, button("RELOAD"), false)
	await secs(0.1)
	check(a.reload_left > 0.0 and a.input.reload_button() == "RELOAD", "RELOAD reloads")
	for one in TouchControls.BUTTONS:
		for two in TouchControls.BUTTONS:
			if one < two:
				var room: float = (TouchControls.BUTTONS[one][0] - TouchControls.BUTTONS[two][0]).length()
				check(room > (TouchControls.BUTTONS[one][1] + TouchControls.BUTTONS[two][1]) * 1.05, "%s and %s don't overlap" % [one, two])
	a.boost = 100.0
	var side := a.position
	finger(0, button("DODGE L"), true)
	finger(0, button("DODGE L"), false)
	await secs(0.3)
	check((a.position - side).dot(Basis(Vector3.UP, deg_to_rad(a.yaw)).x) < -2.0, "DODGE L goes left")

	# pausing drops every finger, so nothing is stuck down afterwards
	finger(0, stick, true)
	slide(0, stick + Vector2(0, -115), Vector2(0, -115))
	main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(main.paused and not touch.visible and touch.move == Vector2.ZERO, "the Back button pauses and lets go")
	main.resume()
	check(touch.visible and not main.paused, "carry on brings the controls back")
	var p := TouchControls.PAUSE.get_center() + Vector2(touch.size.x / touch._k() / 2.0, 0)
	finger(3, p, true)
	finger(3, p, false)
	check(main.paused, "the pause button pauses")
	Settings.picture = (Settings.picture + 1) % Tablet.PICTURES.size()
	main.use_settings()
	check(is_equal_approx(main.views[0]._view.scaling_3d_scale, Tablet.PICTURES[2].scale), "PICTURE changes the view at once")
	main.resume()
	for i in Tablet.PICTURES.size():
		Settings.picture = i
		main.views[0].set_picture()
		check(main.views[0]._view.msaa_3d == Viewport.MSAA_DISABLED, "no smoothed edges on %s, or the tablet runs out of memory" % Tablet.PICTURES[i].name)
	check(main.views[0].whole and main.views[0]._view == root and root.get_camera_3d() == main.views[0].camera and not main._back.visible,
		"one player is drawn straight to the screen")
	check(main.views[0]._hud.size.is_equal_approx(main.views[0].size), "with the bars over all of it")
	var drawn: Array = a.model.find_children("*", "MeshInstance3D", true, false).filter(func(m): return m.mesh != null)
	check(drawn.size() > 8 and drawn.size() < 20, "a mech is few things to draw (%d)" % drawn.size())
	# see-through cover, in the one mesh the tablet draws
	var box: Node3D = main.arena._solid.keys()[26]
	main.arena.set_ghosts(0, [box, main.arena._solid.keys()[35]])
	var mat: ShaderMaterial = main.arena._joined[0].material_override
	check(mat.get_shader_parameter("hidden_low") == 1 << 26 and mat.get_shader_parameter("hidden_high") == 1 << 5, "cover in the way is left out")
	check(main.arena._joined[1].material_override.get_shader_parameter("hidden_low") != 1 << 26, "but only for that player")
	check(main.arena._ghost[box].get_layer_mask_value(3), "and its ghost is shown instead")
	main._on_pad(0, true)
	check(not touch.visible and a.input.touch == null and a.input.pad == 0, "a controller takes over from touch")
	main._on_pad(0, false)
	main.resume()
	check(touch.visible and a.input.touch == touch, "and touch comes back when it is switched off")
	main.show_menu()
	main._speed_test()
	await secs(3.2 * 2 * SpeedTest.WAYS.size() + 6.0)
	var t: SpeedTest = main._overlay.get_child(0)
	check(t.results.size() == SpeedTest.WAYS.size() and t.results.all(func(r): return r[1] > 1.0 and r[2] > 1.0) and t.size.y > 100.0, "the speed test ends with a list of results")
	main.show_menu()
	await secs(0.1)
	check(main._overlay.get_child_count() == 0 and not root.disable_3d and root.scaling_3d_scale == 1.0 and main._back.visible and touch.modulate.a == 1.0, "and leaves nothing changed")
	# the speed sinking: ask for new screen buffers, but not over and over when that doesn't help
	var w: ScreenWatch = main._watch
	w.set_process(false)
	var was := w.asked
	main.start(main.Mode.COMPUTER)
	check(w.asked == was + 1, "a new match gets new screen buffers")
	for v in [47.0, 47.0, 47.0, 46.0, 40.0, 47.0]:
		w.look(v, 5.0)
	check(w.asked == was + 1, "a steady speed is left alone")
	w.look(30.0, 5.0)
	check(w.asked == was + 2, "a sinking one gets new buffers")
	for i in 20:
		w.look(47.0, 5.0)
	check(w.asked == was + 2 and w._gap == ScreenWatch.GAP, "once is enough when it helps")
	for i in 60:
		w.look(24.0, 5.0)
	check(w.asked > was + 3 and w.asked <= was + 7, "always slow: it tries less and less often (%d in 5 minutes)" % (w.asked - was - 2))
	w.set_process(true)
	main.show_menu()

	# Tanker on the tablet: its own pieces, joined like the Rustback's, and its wheels and tracks still move
	main.pads = []
	Settings.mech[0] = Mech.TANKER
	main.start(main.Mode.PRACTICE)
	main.mechs[0].input.scripted = true
	await secs(3.3)
	var tank: Mech = main.mechs[0]
	var model := tank.model as TankerModel
	var parts: Array = model.find_children("*", "MeshInstance3D", true, false).filter(func(m): return m.mesh != null and m.material_override == model._light)
	check(model != null and parts.size() == 24, "Tanker is one thing to draw for each piece that moves, the rocket pod too (%d)" % parts.size())
	var other: Array = main.mechs[1].model.find_children("*", "MeshInstance3D", true, false).filter(func(m): return m.mesh != null)
	check(not parts.any(func(p): return other.any(func(o): return o.mesh == p.mesh)), "and none of them is a piece of the Rustback")
	var wheel: Node3D = model._wheels[0][0][0]
	var turned := wheel.rotation.x
	var at := tank.position
	tank.input.move = Vector2(0, 1)
	await secs(0.5)
	tank.input.move = Vector2.ZERO
	check(tank.position.distance_to(at) > 2.0 and wheel.rotation.x != turned and wheel.get_child_count() == 0 and wheel is MeshInstance3D, "its wheels still turn as it drives")
	check(model._blob.get_parent() == model, "it has a shadow under it")
	# the hammer on the tablet
	main.show_menu()
	Settings.mech = [0, 0]
	Settings.left[0] = Mech.HAMMER
	main.start(main.Mode.PRACTICE)
	await secs(3.3)
	var ham: Mech = main.mechs[0]
	var foe: Mech = main.mechs[1]
	check(touch.left_word == "HAMMER" and ham.model.hammer != null and ham.model.pod == null, "with the hammer picked, the left side's button says HAMMER")
	foe.reset(Vector3(30, 0, 2), Vector3(30, 0, 30))
	ham.reset(Vector3(30, 0, 8.5), Vector3(30, 3, -200))
	ham.can_act = true
	await secs(0.2)
	finger(1, button("ROCKET"), true)
	await secs(0.1)
	finger(1, button("ROCKET"), false)
	await secs(0.8)
	check(foe.health < foe.max_health and main.sound.played.get("hammer_hit", 0) > 0 and main.blasts.bits_out() > 0, "pressing it swings the hammer, and the blow lands with a clang and sparks")
	# a challenge on the tablet: one player, and an arena with more pieces than the first two numbers of the shader can hold
	Settings.mech = [0, 0]
	Settings.left = [0, 0]
	Settings.challengers = 2
	main.start(main.Mode.CHALLENGE)
	check(main.people == 1 and main.solo and main.views[0].whole, "a challenge is for one player, whatever the settings file asks for")
	var decks: ThreeDecks = main.arena
	var keys: Array = decks._solid.keys()
	check(keys.size() - 2 > 60 and keys.size() - 2 <= 90, "the shader can hide every piece (%d)" % (keys.size() - 2))
	decks.set_ghosts(0, [keys[62]])
	check(decks._joined[0].material_override.get_shader_parameter("hidden_more") == 1 << 2, "also the last ones")
	check(decks.gates.all(func(g): return decks._solid[g].mesh != null), "the gates are drawn on their own, so they can move")
	main.challenge._coming = [[FoeModel.WRECKER, 0.0]]
	main.challenge.wave = 0
	main.challenge.phase = Challenge.Phase.FIGHT
	main._let_act(true)
	main.state = main.State.FIGHT
	await secs(1.5)
	var boss: Mech = main.challenge.boss
	var bits: Array = boss.model.find_children("*", "MeshInstance3D", true, false).filter(func(m): return m.mesh != null)
	check(boss.is_on_floor() and bits.size() < 24, "the boss is few things to draw (%d)" % bits.size())
	main.show_menu()
	Settings.mech = [0, 0]
	Settings.left = [0, 0]
	DirAccess.remove_absolute(Settings.path)
	print("%d passed, %d failed" % [passed, failed])
	quit(1 if failed else 0)
