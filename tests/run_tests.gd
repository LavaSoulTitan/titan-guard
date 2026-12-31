extends SceneTree
## Plays the game with made-up button presses and checks the rules. Never touches saves
## (there are none yet). Run it with:
##   godot --headless --path . --fixed-fps 60 --quit-after 60000 -s tests/run_tests.gd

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


func begin(mode: int) -> void:
	main.start(mode)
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


## The spot under a foot's toes (or heel), in the world.
func sole(m: Mech, foot: int, ahead: float) -> Vector3:
	return m.model.foot[foot].global_transform * (Vector3(0, -MechModel.ANKLE, ahead) / MechModel.SIZE)


## The model agrees with the rules: feet don't skid or sink, and the gun is where shots start.
func looks(m: Mech) -> void:
	for way in [1.0, -1.0, 0.5, 2.0, 0.9]:          # 2 = at a sprint, 0.9 = crouched
		place(m, Vector3(30, 0, 30 if way > 0.0 else 0), Vector3(30, 3, -30))
		m.input.move = Vector2(0, minf(way, 1.0))
		m.input.sprint = way > 1.0
		if way == 0.9:
			await duck(m)
		await secs(0.7)
		var skid := 0.0
		var down := 0
		var low := 0.0
		var off := 0.0
		var was := [null, null]
		for i in 60:
			await process_frame
			m._pose(0.0)               # as it will be drawn this frame
			for f in 2:
				var toe := sole(m, f, MechModel.TOE)
				low = minf(low, minf(toe.y, sole(m, f, -MechModel.HEEL).y))
				if toe.y < 0.02:
					if was[f] != null:
						skid += Vector2(toe.x - was[f].x, toe.z - was[f].z).length()
						down += 1
					was[f] = toe
				else:
					was[f] = null
			var tip: Vector3 = m.model.gun.global_transform * Vector3(0, 0, Mech.BARREL / MechModel.SIZE)
			off = maxf(off, tip.distance_to(m.muzzle()))
		var speed := skid / maxf(down, 1.0) * 60.0
		check(down > 20 and speed < 0.8, "a foot on the floor stays put, %s (slides %.2f m/s)" % ["at a sprint" if way > 1.0 else "crouched" if way == 0.9 else "walking at %d%%" % (way * 100.0), speed])
		check(low > -0.08, "feet don't sink into the floor (%.2f m)" % low)
		check(off < 0.2, "shots leave from the end of the gun's barrel (%.2f m off)" % off)
	m.input.move = Vector2.ZERO
	m.input.sprint = false
	await secs(1.0)
	var rest: Vector3 = m.model.gun.global_transform * Vector3(0, 0, Mech.BARREL / MechModel.SIZE)
	check(rest.distance_to(m.muzzle()) < 0.05, "standing still they match exactly (%.3f m)" % rest.distance_to(m.muzzle()))
	m.input.jump = true
	await secs(0.05)
	m.input.jump = false
	var sunk := 0.0
	for i in 90:
		await process_frame
		m._pose(0.0)
		for f in 2:
			sunk = minf(sunk, minf(sole(m, f, MechModel.TOE).y, sole(m, f, -MechModel.HEEL).y))
	check(sunk > -0.08, "a hard landing bends the knees, not the floor (%.2f m)" % sunk)


## Press the crouch button once.
func duck(m: Mech) -> void:
	await physics_frame
	m.input.duck = true                # for exactly one tick
	await physics_frame
	m.input.duck = false
	await secs(0.4)


## Crouching: shorter, slower, and out of the way of shots.
func crouches(m: Mech, foe: Mech) -> void:
	place(m, Vector3(30, 0, 30), Vector3(30, 3, 0))
	await secs(0.1)
	var gun := m.gun_pivot().y
	await duck(m)
	check(m.ducking and m._shape.height < 4.0 and m.gun_pivot().y < gun - 0.9, "crouching makes it shorter, gun and all (%.1f m lower)" % (gun - m.gun_pivot().y))
	m.input.move = Vector2(0, 1)
	await secs(0.8)
	check(absf(m.velocity.length() - Tuning.DUCK_SPEED) < 0.3, "it creeps along (%.0f m/s)" % m.velocity.length())
	m.input.sprint = true
	await secs(0.5)
	check(not m.ducking and m._shape.height == Mech.TALL and m.velocity.length() > 12.0, "sprinting stands it up")
	m.input.sprint = false
	m.input.move = Vector2.ZERO
	await secs(0.5)
	await duck(m)
	await duck(m)
	check(not m.ducking, "pressing again stands it up")
	await duck(m)
	m.input.jump = true
	await secs(0.15)
	m.input.jump = false
	check(not m.ducking and m.position.y > 0.5, "jumping stands it up")
	await secs(1.0)
	# a shot at its head goes over when it crouches
	for down in [false, true]:
		place(m, Vector3(30, 0, 30), Vector3(30, 3, 0))
		place(foe, Vector3(30, 0, 8), Vector3(30, 4.6, 30))
		foe.input.used_mouse = true
		if down:
			await duck(m)
			foe.look_towards(Vector3(30, 4.6, 30))
		await secs(0.1)
		foe.input.fire = true
		await secs(0.05)
		foe.input.fire = false
		await secs(0.8)
		check((m.health == m.max_health) == down, "a shot at its head %s" % ("goes over it when it crouches" if down else "hits it standing"))
	# behind one container, standing it can be shot, crouched it can't
	place(foe, Vector3(0, 0, 0), Vector3(0, 3, 30))
	place(m, Vector3(0, 0, 24.5), Vector3(0, 3, 0))
	await secs(0.1)
	var top := func() -> bool:
		var hit := foe.ray(foe.gun_pivot(), m.global_position + Vector3(0, m._shape.height - 0.4, 0))
		return not hit.is_empty() and hit.collider == m
	var before: bool = top.call()
	await duck(m)
	check(before and not top.call(), "behind a single container it is out of sight only when crouched")
	place(m, Vector3(30, 0, 30), Vector3(30, 3, 0))
	check(not m.ducking and m._shape.height == Mech.TALL, "a new round starts standing up")
	foe.input.used_mouse = false


## Sprinting and dodging: fast, short, and they share one store of energy.
func bursts(m: Mech, foe: Mech) -> void:
	foe.reset(Vector3(-30, 0, -36), Vector3.ZERO)
	place(m, Vector3(30, 0, 34), Vector3(30, 3, -30))
	m.input.move = Vector2(0, 1)
	m.input.sprint = true
	await secs(1.0)
	check(absf(-m.velocity.z - Tuning.SPRINT_SPEED) < 0.5, "a sprint is much faster than a walk (%.0f against %.0f m/s)" % [-m.velocity.z, Tuning.WALK_SPEED])
	await secs(100.0 / Tuning.SPRINT_COST)
	check(-m.velocity.z < Tuning.WALK_SPEED + 0.5, "it only lasts a few seconds, then it walks (%.0f m/s)" % -m.velocity.z)
	m.input.sprint = false
	m.input.move = Vector2.ZERO
	await secs(Tuning.BOOST_DELAY + 100.0 / Tuning.BOOST_FILL + 0.2)
	check(m.boost == 100.0 and not m.tired, "the energy fills up again")
	place(m, Vector3(20, 0, 34), Vector3(20, 3, -30))
	await secs(0.2)
	main.sound.played.clear()
	var from := m.position
	var top := 0.0
	var took := 0.0
	m.input.move = Vector2(0, 1)      # the stick doesn't matter
	m.input.dodge = 1
	await physics_frame
	await physics_frame
	m.input.dodge = 0
	m.input.move = Vector2.ZERO
	while m.dodging and took < 2.0:
		await physics_frame
		took += 1.0 / 120.0
		top = maxf(top, m.position.y)
	await secs(0.2)
	var far := m.position.x - from.x
	check(far > 5.0 and far < 10.0 and took < 0.45, "a dodge throws it sideways fast (%.1f m in %.2f s)" % [far, took])
	check(top > 0.2 and top < 1.2, "much lower than a jump (%.1f m)" % top)
	check(main.sound.played.get("dodge", 0) == 1, "and it has its own sound")
	# as many as it can, for a second and a half
	place(m, Vector3(0, 0, 36), Vector3(0, 3, -30))
	main.sound.played.clear()
	for i in 180:
		m.input.dodge = 1 if i % 120 < 60 else -1
		await physics_frame
	m.input.dodge = 0
	m.input.move = Vector2.ZERO
	var count: int = main.sound.played.get("dodge", 0)
	check(count == 2, "only two dodges in a row, then it needs a rest (%d in 1.5 s)" % count)
	# a dodge gets out of the way of a shot already on its way
	await secs(0.5)
	place(m, Vector3(30, 0, 34), Vector3(30, 3, 4))
	place(foe, Vector3(30, 0, 4), Vector3(30, 3, 34))
	await secs(0.1)
	foe.input.fire = true
	await secs(0.05)
	foe.input.fire = false
	check(main.shots.live_count() == 1, "(one shot is on its way)")
	m.input.dodge = -1
	await secs(0.05)
	m.input.dodge = 0
	m.input.move = Vector2.ZERO
	await secs(1.0)
	check(m.health == m.max_health, "a dodge gets out of the way of a shot from 30 m")


## The rocket pod on the left side: rockets, blasts, shoves and crates that break.
func rockets(a: Mech, b: Mech) -> void:
	var booms := []
	var note := func(at: Vector3, _on_floor: bool): booms.append(at)
	main.shots.exploded.connect(note)
	# one pull, one rocket: it starts slowly, speeds up, and blows up on the mech the crosshair is on
	place(b, Vector3(30, 0, 2), Vector3(30, 0, 30))
	place(a, Vector3(30, 0, 32), b.global_position + Mech.CHEST)
	await secs(0.1)
	a.input.fire2 = true
	await secs(0.05)
	check(a.rockets == Tuning.ROCKET_PACK - 1 and main.shots.rockets_flying() == 1 and a.ammo == Tuning.MAGAZINE, "the left side fires a rocket, and the blaster stays full")
	var flying: Dictionary = main.shots._rockets.filter(func(r): return r.live)[0]
	var slow: float = flying.speed
	await secs(0.4)
	check(a.rockets == Tuning.ROCKET_PACK - 1, "holding the trigger doesn't empty the pod at once")
	a.input.fire2 = false
	check(slow < Tuning.SHOT_SPEED * 0.4 and flying.speed > slow + 10.0 and flying.speed <= Tuning.ROCKET_TOP, "a rocket starts slowly and speeds up (%d, then %d m/s)" % [slow, flying.speed])
	await secs(1.0)
	check(booms.size() == 1 and booms[0].distance_to(Vector3(30, Mech.CHEST.y, 2)) < 2.0, "it blows up on the mech the crosshair was on")
	check(is_equal_approx(b.health, Tuning.HEALTH - Tuning.ROCKET_DAMAGE), "and does its full damage (%.0f)" % (Tuning.HEALTH - b.health))
	check(b.global_position.z < 1.5 and absf(b.global_position.x - 30.0) < 0.6, "the blast shoves it straight back (%.1f m)" % (2.0 - b.global_position.z))
	check(main.sound.played.get("rocket", 0) > 0 and main.sound.played.get("explosion", 0) > 0, "with a whoosh and a boom")
	# shoved, it can still act: nothing stuns a mech
	place(b, Vector3(30, 0, 2), Vector3(30, 0, 30))
	place(a, Vector3(30, 0, 32), b.global_position + Mech.CHEST)
	await secs(0.1)
	a.input.fire2 = true
	await secs(0.05)
	a.input.fire2 = false
	while booms.size() < 2:
		await physics_frame
	b.input.fire = true
	await secs(0.1)
	b.input.fire = false
	check(b.can_act and b.ammo < Tuning.MAGAZINE, "a mech that was just shoved can still shoot: nothing stuns it")
	var in_air := 0.1
	while not b.is_on_floor() and in_air < 2.0:
		await physics_frame
		in_air += 1.0 / 120.0
	check(in_air < 0.5, "the blast lifts it off its feet for less than half a second (%.2f s)" % in_air)
	b.input.dodge = 1
	await secs(0.05)
	b.input.dodge = 0
	check(b.dodging, "and it can dodge again as soon as its feet are back on the floor")
	await secs(1.5)
	# beside a mech: less damage, and it is shoved away from the blast
	place(b, Vector3(30, 0, 2), Vector3(30, 0, 30))
	place(a, Vector3(30, 0, 32), Vector3(30, 0, 6.5))
	await secs(0.1)
	a.input.fire2 = true
	await secs(0.05)
	a.input.fire2 = false
	await secs(1.6)
	var lost := Tuning.HEALTH - b.health
	check(booms.size() == 3 and lost > 3.0 and lost < Tuning.ROCKET_DAMAGE - 3.0, "a rocket on the floor beside a mech hurts it less (%.0f)" % lost)
	check(b.global_position.z < 1.8, "and shoves it away from the blast, less far (%.1f m)" % (2.0 - b.global_position.z))
	# a side-step dodges one, and so does a dodge when it is aimed at the feet
	place(b, Vector3(30, 0, 2), Vector3(30, 0, 30))
	place(a, Vector3(30, 0, 30), b.global_position + Mech.CHEST)
	await secs(0.1)
	b.input.move = Vector2(1, 0)
	a.input.fire2 = true
	await secs(0.05)
	a.input.fire2 = false
	await secs(1.6)
	b.input.move = Vector2.ZERO
	check(b.health == Tuning.HEALTH, "side-stepping dodges a rocket from 28 m")
	place(b, Vector3(30, 0, 2), Vector3(30, 0, 30))
	place(a, Vector3(30, 0, 30), b.global_position + Vector3(0, 0.1, 0))
	await secs(0.1)
	a.input.fire2 = true
	await secs(0.05)
	a.input.fire2 = false
	await secs(0.35)
	b.input.dodge = 1
	await secs(0.05)
	b.input.dodge = 0
	await secs(1.5)
	check(booms.size() == 5 and booms[4].distance_to(Vector3(30, 0, 2)) < 4.0 and b.health == Tuning.HEALTH, "a dodge gets clear of a rocket aimed at its feet (which lands %.1f m from where it stood)" % booms[-1].distance_to(Vector3(30, 0, 2)))
	# its own blast shoves a mech but doesn't hurt it
	place(a, Vector3(20, 0, 8), Vector3(0, 3, 8))        # 3 m from the side of the tall containers
	await secs(0.1)
	a.input.fire2 = true
	await secs(0.05)
	a.input.fire2 = false
	while booms.size() < 6:
		await physics_frame
	await process_frame
	await process_frame
	check(a.kick > 0.0 and main.views[0].camera.global_position.y < a.camera_transform().origin.y - 0.01, "a blast nearby thumps the camera down")
	var eye_before := a.camera_transform()
	await secs(0.6)
	check(booms.size() == 6 and a.health == Tuning.HEALTH and a.global_position.x > 20.4, "a mech's own blast shoves it back but doesn't hurt it (%.1f m)" % (a.global_position.x - 20.0))
	check(a.kick == 0.0 and absf(a.camera_transform().basis.z.dot(eye_before.basis.z) - 1.0) < 0.0001, "the thump fades in half a second and never moves the aim")
	await secs(0.6)
	# cover stops a blast
	place(b, Vector3(17, 0, -23.2), Vector3(17, 0, 0))
	place(a, Vector3(17, 0, -2), Vector3(17, 2, -18.2))
	await secs(0.1)
	a.input.fire2 = true
	await secs(0.05)
	a.input.fire2 = false
	await secs(1.2)
	check(booms.size() == 7 and absf(booms[6].z + 18.2) < 0.2, "(a rocket lands on the far side of a container, %.1f m from a mech)" % (booms[-1].z - b.global_position.z))
	check(b.health == Tuning.HEALTH and b.global_position.distance_to(Vector3(17, 0, -23.2)) < 0.2, "cover stops a blast: no damage, no shove")
	# cover between a mech and its pod: the rocket goes off on the mech's side of it
	place(a, Vector3(20, 0, 8), Vector3(0, 3, 8))
	main.shots.launch(a, Vector3(15.0, 5, 8), Vector3(14.1, 5, 8), Vector3(0, 5, 8))
	await secs(0.1)
	check(booms.size() == 8 and absf(booms[-1].x - 15.8) < 0.1 and main.shots.rockets_flying() == 0, "a pod poked into cover can't fire through it")
	await secs(1.0)
	# the reload button fills the pod, and the blaster with it if that isn't full
	place(a, Vector3(30, 0, 32), Vector3(30, 3, 0))
	var whooshes: int = main.sound.played.rocket
	a.input.fire2 = true
	await secs(Tuning.ROCKET_GAP * (Tuning.ROCKET_PACK - 1) + 0.3)
	check(a.rockets == 0 and main.sound.played.rocket - whooshes == Tuning.ROCKET_PACK, "the pod holds %d rockets, one every %.1f s" % [Tuning.ROCKET_PACK, Tuning.ROCKET_GAP])
	await secs(Tuning.ROCKET_GAP + 0.2)
	a.input.fire2 = false
	check(a.rockets == 0 and a.rocket_reload == 0.0 and main.sound.played.rocket - whooshes == Tuning.ROCKET_PACK, "empty, it waits for the reload button")
	a.input.reload = true
	await secs(0.05)
	a.input.reload = false
	check(a.rocket_reload > 0.0 and a.reload_left == 0.0, "reload fills the pod, and leaves a full blaster alone")
	a.input.fire = true
	a.input.fire2 = true
	await secs(0.3)
	a.input.fire = false
	check(a.rockets == 0 and a.ammo < Tuning.MAGAZINE, "the blaster still fires while the pod reloads")
	await secs(Tuning.ROCKET_RELOAD)
	a.input.fire2 = false
	check(a.rockets == Tuning.ROCKET_PACK - 1, "after %d seconds the pod is full and fires again" % Tuning.ROCKET_RELOAD)
	await secs(1.0)

	# crates break: eight blaster shots, or one rocket anywhere near
	main.arena.restore()
	var crate := Vector3(-22, 0, 5)
	var cell: Vector2i = main.arena.cell_of(crate)
	check(main.arena.crates().size() == 4 and main.arena.grid.is_point_solid(cell), "(four crates, and the computer's mechs walk round them)")
	place(b, Vector3(-22, 0, -3), crate)
	place(a, Vector3(-22, 0, 20), crate + Vector3(0, 1.2, 0))
	await secs(0.1)
	a.input.fire = true
	while a.ammo > Tuning.MAGAZINE - 7:
		await physics_frame
	a.input.fire = false
	await secs(0.5)
	check(main.arena.crates().size() == 4 and b.health == Tuning.HEALTH, "a crate stands up to seven blaster shots")
	a.input.fire = true
	await secs(0.05)
	a.input.fire = false
	await secs(0.5)
	check(main.arena.crates().size() == 3, "the eighth breaks it")
	check(main.blasts.bits_out() > 4 and main.sound.played.get("crate_break", 0) > 0, "it bursts into pieces, with a crash")
	check(not main.arena.grid.is_point_solid(cell), "the computer's mechs can walk where it stood")
	place(a, Vector3(-22, 0, 20), b.global_position + Mech.CHEST)
	await secs(0.1)
	a.input.fire = true
	await secs(0.05)
	a.input.fire = false
	await secs(0.6)
	check(b.health < Tuning.HEALTH, "and it no longer stops shots")
	b.input.move = Vector2(0, 1)
	await secs(1.2)
	b.input.move = Vector2.ZERO
	check(b.global_position.z > 5.0, "or mechs")
	place(b, Vector3(30, 0, -30), Vector3(0, 0, 0))
	place(a, Vector3(22, 0, 12), Vector3(22, 0, -1.5))
	await secs(0.1)
	a.input.fire2 = true
	await secs(0.05)
	a.input.fire2 = false
	await secs(1.2)
	check(main.arena.crates().size() == 2, "a rocket on the floor near a crate smashes it")
	main._start_round()
	await secs(Tuning.COUNTDOWN + 0.2)
	check(main.arena.crates().size() == 4 and main.arena.grid.is_point_solid(cell) and a.rockets == Tuning.ROCKET_PACK and main.shots.rockets_flying() == 0, "a new round: the crates are back and the pods are full")
	place(b, Vector3(-22, 0, -3), crate)
	place(a, Vector3(-22, 0, 20), crate + Vector3(0, 1.2, 0))
	await secs(0.1)
	a.input.fire = true
	await secs(0.05)
	a.input.fire = false
	await secs(0.6)
	check(b.health == Tuning.HEALTH, "and stop shots again")
	main.shots.exploded.disconnect(note)
	# the pod is a part like any other: cover keeps it out, and the arm it replaced isn't there to bump into anything
	place(a, Vector3(19, 0, 8), Vector3(19, 3, -30))      # the tall containers' side is at x = 15.8, on its left
	a.input.move = Vector2(-1, 0)
	await secs(1.5)
	a.input.move = Vector2.ZERO
	await secs(0.5)
	var side := a.pod_pivot().x - 0.5
	check(side > 15.8 and side < 16.4, "walking sideways into tall cover, the rocket pod stops at it (%.2f m clear)" % (side - 15.8))
	var arm: Node3D = a.model._arm[0]
	check(not arm.visible and a.model._hull_bits.all(func(bit): return bit[0] != arm and not arm.is_ancestor_of(bit[0])), "the arm the pod replaced can't bump into anything")


## EFFECTS: MAX, a PC's richest level: a rocket's thin line of smoke and a blast of real smoke, which never flashes.
func max_effects(a: Mech, b: Mech) -> void:
	var real: BlastMax = main.blasts.real
	var top := Blasts.LEVELS.size() - 1
	check(Blasts.LEVELS[top].name == "MAX" and Settings.effects == top and real != null and main.blasts.real_now(), "a PC starts on EFFECTS: MAX")
	main.arena.restore()
	place(b, Vector3(30, 0, 2), Vector3(30, 0, 30))
	place(a, Vector3(30, 0, 32), b.global_position + Mech.CHEST)
	await secs(5.0)                        # the smoke of the blasts before has gone
	check(real.puffs_out() == 0 and real.glare() == 0.0, "five seconds after the last blast its smoke and light have gone")
	var laid := real.threads_made
	a.input.fire2 = true
	await secs(0.05)
	a.input.fire2 = false
	await secs(0.5)
	check(real.threads_made > laid + 20, "a flying rocket lays a thin line of smoke (%d patches in half a second)" % (real.threads_made - laid))
	check(main.blasts._smoke.all(func(s): return s.left <= 0.0) and real._rockets.any(func(r): return r.live), "in place of the puffs of the other levels, with a flame at its tail")
	var glare := []
	for i in 240:
		await physics_frame
		glare.append(real.glare())
	var peak: float = glare.max()
	var at: int = glare.find(peak)
	var first: int = glare.find(glare.filter(func(g): return g > 0.0)[0])
	var falls := true
	for i in range(at + 1, glare.size()):
		falls = falls and glare[i] <= glare[i - 1] + 0.001
	check(peak > 5.0 and peak <= BlastMax.LIGHT_PEAK and at - first <= 8, "the blast lights up the deck in a moment (to %.0f)" % peak)
	check(falls and glare[mini(at + 36, glare.size() - 1)] > peak * 0.15, "and that light only goes down from there, slowly (%.0f%% is left after 0.3 s)" % (100.0 * glare[mini(at + 36, glare.size() - 1)] / peak))
	check(real.puffs_out() > 50 and main.blasts._flames.all(func(f): return f.left <= 0.0), "the blast is smoke and haze (%d patches), not the fireball of the other levels" % real.puffs_out())
	check(main.blasts.bits_out() >= 6, "burning bits fly out of it")
	await secs(5.0)
	check(real.puffs_out() == 0, "five seconds later the smoke has cleared")
	# two blasts close together: the second lights up much less, so quick blasts glow and never flicker
	for k in real._marks:
		k.t = BlastMax.MARK_TIME
		k.node.visible = false
	var hanging := real.puffs_out()
	real.burst(Vector3(30, 1, 10), true)
	await secs(0.25)
	check(real.puffs_out() > hanging + 100 and real._marks.any(func(k): return k.node.visible), "a blast on the deck also throws out a ring of dust and leaves a burn mark")
	var before := real.glare()
	real.burst(Vector3(30, 1, 12), true)
	await secs(0.06)
	check(real.glare() - before < peak * 0.5 and real.glare() <= BlastMax.LIGHT_PEAK, "a second blast a quarter of a second after the first adds less than half its light (%.0f on top of %.0f)" % [real.glare() - before, before])
	await secs(5.0)
	# the other levels leave all of this alone
	Settings.effects = top - 1
	laid = real.threads_made
	place(b, Vector3(30, 0, 2), Vector3(30, 0, 30))
	place(a, Vector3(30, 0, 32), b.global_position + Mech.CHEST)
	await secs(0.1)
	a.input.fire2 = true
	await secs(0.05)
	a.input.fire2 = false
	await secs(1.5)
	check(real.threads_made == laid and real.puffs_out() == 0 and real.glare() == 0.0 and main.blasts._smoke.any(func(s): return s.left > 0.0), "on FULL a rocket and its blast look as they did before")
	Settings.effects = top
	await secs(2.0)


## The hammer fist, which a player can pick for the left side in place of the rocket pod.
func hammer() -> void:
	main.pads = [0, 1]
	Settings.left = [Mech.HAMMER, 0]
	Settings.write()
	await begin(main.Mode.VERSUS)
	var a: Mech = main.mechs[0]
	var b: Mech = main.mechs[1]
	check(a.left == Mech.HAMMER and a.model.hammer != null and a.model.pod == null and b.model.pod != null and b.model.hammer == null, "that mech has a hammer on its left arm and no rocket pod; the other keeps its pod")
	check(a.model._hull_bits.any(func(bit): return bit[0] == a.model.hammer or a.model.hammer.is_ancestor_of(bit[0])), "the hammer is one of the parts that cover keeps out")
	check(a.model.hammer.global_position.y > 2.2, "it is carried cocked, its head above the legs (%.1f m up)" % a.model.hammer.global_position.y)
	var hits := func() -> int: return main.sound.played.get("hammer_hit", 0)
	var swings := func() -> int: return main.sound.played.get("hammer_swing", 0)
	# one pull: the arm goes up, then the swing throws the mech forward and the blow lands
	place(b, Vector3(30, 0, 2), Vector3(30, 0, 30))
	place(a, Vector3(30, 0, 8.5), Vector3(30, 3, -200))
	await secs(0.2)
	var rest: float = a.model._arm[0].rotation.x
	a.input.fire2 = true
	await secs(0.05)
	a.input.fire2 = false
	await secs(Tuning.HAMMER_WINDUP - 0.1)
	check(b.health == Tuning.HEALTH and absf(a.global_position.z - 8.5) < 0.3 and a.model._arm[0].rotation.x < rest - 1.5, "the left trigger raises the hammer first: nothing is hit yet and the mech has not moved")
	await secs(0.1 + Tuning.HAMMER_STRIKE + 0.3)
	var lunge: float = 8.5 - a.global_position.z
	check(is_equal_approx(b.health, Tuning.HEALTH - Tuning.HAMMER_DAMAGE), "then the blow lands on a mech 6.5 m away (%.0f damage)" % (Tuning.HEALTH - b.health))
	check(lunge > 2.0, "because the swing throws the mech forward, up against it (%.1f m)" % lunge)
	check(b.global_position.z < 0.0 and absf(b.global_position.x - 30.0) < 0.8, "the mech it hits is thrown straight back (%.1f m)" % (2.0 - b.global_position.z))
	check(swings.call() == 1 and hits.call() == 1 and main.shots.rockets_flying() == 0, "with a rush of air and a clang, and no rocket")
	b.input.move = Vector2(1, 0)
	var x: float = b.global_position.x
	await secs(0.4)
	b.input.move = Vector2.ZERO
	check(absf(b.global_position.x - x) > 1.0, "the mech that was hit can still walk: nothing stuns it")
	await secs(1.0)
	check(swings.call() == 1 and a.swing < 0.0 and is_equal_approx(b.health, Tuning.HEALTH - Tuning.HAMMER_DAMAGE), "one pull is one swing")
	# out of reach
	place(b, Vector3(30, 0, 2), Vector3(30, 0, 30))
	place(a, Vector3(30, 0, 14), Vector3(30, 3, -200))
	await secs(0.1)
	a.input.fire2 = true
	await secs(0.9)
	lunge = 14.0 - a.global_position.z
	check(b.health == Tuning.HEALTH and hits.call() == 1, "a swing from 12 m away misses, and is silent but for the rush of air")
	check(lunge > 2.0 and lunge < 4.5, "with nothing in its way the swing carries the mech %.1f m forward" % lunge)
	await secs(1.3)
	a.input.fire2 = false
	check(swings.call() >= 4, "holding the trigger swings again and again (%d times in 2.2 s)" % (swings.call() - 1))
	await secs(1.0)
	# a dodge beats it
	for way in [1, -1]:
		place(b, Vector3(30, 0, 2), Vector3(30, 0, 30))
		place(a, Vector3(30, 0, 8.5), Vector3(30, 3, -200))
		await secs(0.1)
		a.input.fire2 = true
		await secs(0.15)                   # the other player sees the arm go up
		a.input.fire2 = false
		b.input.dodge = way
		await secs(0.05)
		b.input.dodge = 0
		await secs(0.8)
		check(b.health == Tuning.HEALTH, "a dodge to the %s when the arm goes up gets clear of the blow (%.1f m aside)" % ["right" if way == 1 else "left", absf(b.global_position.x - 30.0)])
		await secs(0.6)
	# cover stops it
	var way_x := Vector3(-1, 0, 0)
	place(a, Vector3(-10.8, 0, -5), Vector3(-30, 3, -5))
	place(b, Vector3(-15.5, 0, -2.2), Vector3(30, 3, -2.2))
	await secs(0.1)
	var landed: bool = main.shots.hammer(a, way_x)
	check(not landed and b.health == Tuning.HEALTH, "a blow can't reach a mech round the corner of a tall container")
	place(a, Vector3(30, 0, 20), Vector3(-30, 3, 20))
	place(b, Vector3(25.3, 0, 22.8), Vector3(30, 3, 22.8))
	await secs(0.1)
	landed = main.shots.hammer(a, way_x)
	check(landed and b.health < Tuning.HEALTH, "the same blow in the open lands")
	await secs(1.0)
	# the hammer is solid: swung at a container, it stops on it and rings off
	place(b, Vector3(30, 0, 30), Vector3(30, 0, -30))
	place(a, Vector3(-7.2, 0, -8), Vector3(-200, 3, -8))
	await secs(0.2)
	var rung: int = hits.call()
	var inside := 0
	var least := 1.0
	a.input.fire2 = true
	await secs(0.1)
	a.input.fire2 = false
	for i in 50:
		await secs(0.02)
		if a.swing >= 0.0:
			least = minf(least, a.model.swing_stop)
			if a._hammer_met(deg_to_rad(a.yaw)):
				inside += 1
	check(inside == 0 and least < 1.0, "swung at a container, the hammer stops on it and never goes in (the arm got %.0f%% of the way down)" % (least * 100.0))
	check(hits.call() == rung + 1 and b.health == b.max_health, "and it rings off the container with a clang")
	await secs(0.6)
	place(a, Vector3(30, 0, 20), Vector3(30, 3, -200))
	await secs(0.2)
	a.input.fire2 = true
	await secs(0.1)
	a.input.fire2 = false
	await secs(0.45)
	check(a.swing >= 0.0 and a.model.swing_stop == 1.0, "in the open the arm swings all the way")
	await secs(0.8)
	# crates
	main.arena.restore()
	var crates: int = main.arena.crates().size()
	place(b, Vector3(-30, 0, -30), Vector3.ZERO)
	place(a, Vector3(11.6, 0, 15.5), Vector3(11.6, 1.5, -200))
	await secs(0.1)
	a.input.fire2 = true
	await secs(0.05)
	a.input.fire2 = false
	await secs(1.0)
	check(main.arena.crates().size() == crates - 1 and main.sound.played.get("crate_break", 0) > 0, "one blow smashes a crate")
	check(a.loads[0] == 0 and a.reloads[0] == 0.0, "the reload button has nothing to fill on the left")
	# Tanker carries one too, and the computer keeps its rockets
	main.show_menu()
	Settings.mech[0] = Mech.TANKER
	main.pads = [0]
	await begin(main.Mode.COMPUTER)
	a = main.mechs[0]
	b = main.mechs[1]
	check(a.model is TankerModel and a.model.hammer != null and b.left == 0 and b.model.pod != null, "Tanker can carry the hammer; the computer's mechs keep their rocket pods")
	main.brains[0].process_mode = Node.PROCESS_MODE_DISABLED      # the computer's mech stands still for this
	b.input.move = Vector2.ZERO
	b.input.fire = false
	b.input.fire2 = false
	place(b, Vector3(30, 0, 2), Vector3(30, 0, 30))
	place(a, Vector3(30, 0, 9), Vector3(30, 3, -200))
	await secs(0.1)
	a.input.fire2 = true
	await secs(0.05)
	a.input.fire2 = false
	await secs(0.8)
	check(is_equal_approx(b.health, b.max_health - Tuning.HAMMER_DAMAGE), "and its blow lands the same (%.0f of %.0f health left, aim %s, mech at %s)" % [b.health, b.max_health, a.aim_point, b.global_position])
	Settings.mech[0] = 0
	Settings.left = [0, 0]
	Settings.write()
	main.show_menu()


## Any part on either side: what the garage's LEFT SIDE and RIGHT SIDE lines give a mech.
func both_sides() -> void:
	# every pair, on both mechs, is built with the right pieces and none left over
	var wrong := []
	for kind in Mech.KINDS.size():
		for l in Mech.PARTS.size():
			for r in Mech.PARTS.size():
				var stand := Node3D.new()
				root.add_child(stand)
				var m: MechModel = TankerModel.new() if kind == Mech.TANKER else MechModel.new()
				m.sides = [l, r]
				m.setup(Color.WHITE)
				stand.add_child(m)
				m.reset()
				m.pose(0.0, MenuStage.STILL)
				m.measure(0.0, 0.0)
				for i in 2:
					var part: int = [l, r][i]
					var aims: bool = part == Mech.BLASTER or part == Mech.ROCKETS
					var ok: bool = (m.mounts[i] != null) == aims and (m.heads[i] != null) == (part == Mech.HAMMER) and m._arm[i].visible == (part != Mech.ROCKETS)
					# what aims sits on its own side of the mech (x is to the right)
					if aims and signf(m.spots[i].x) != (-1.0 if i == 0 else 1.0):
						ok = false
					if not ok:
						wrong.append("%s %s/%s side %d" % [Mech.KINDS[kind].name, Mech.PARTS[l], Mech.PARTS[r], i])
				stand.free()
	check(wrong.is_empty(), "all 16 pairs of parts fit both mechs, each on its own side %s" % [wrong])
	main.pads = [0, 1]
	var hits := func() -> int: return main.sound.played.get("hammer_hit", 0)
	# two blasters: each trigger fires the one on its side
	Settings.left = [Mech.BLASTER, Mech.ROCKETS]
	Settings.right = [Mech.BLASTER, Mech.ROCKETS]
	Settings.write()
	Settings.left = [0, 0]
	Settings.right = [3, 3]
	Settings.read()
	check(Settings.left == [Mech.BLASTER, Mech.ROCKETS] and Settings.right == [Mech.BLASTER, Mech.ROCKETS], "what each side carries is remembered")
	await begin(main.Mode.VERSUS)
	var a: Mech = main.mechs[0]
	var b: Mech = main.mechs[1]
	place(b, Vector3(30, 0, 2), Vector3(30, 0, 30))
	place(a, Vector3(30, 0, 30), b.global_position + Mech.CHEST)
	await secs(0.2)
	check(a.loads == [Tuning.MAGAZINE, Tuning.MAGAZINE] and b.loads == [Tuning.ROCKET_PACK, Tuning.ROCKET_PACK], "two blasters hold a magazine each, two pods four rockets each")
	check(a.pivot(0).x < a.pivot(1).x - 1.0, "the second blaster is on the left shoulder (%.1f m from the other)" % (a.pivot(1).x - a.pivot(0).x))
	a.input.fire2 = true
	await secs(0.5)
	a.input.fire2 = false
	check(a.loads[0] < Tuning.MAGAZINE and a.loads[1] == Tuning.MAGAZINE and b.health < b.max_health, "the left trigger fires the left blaster only, and it hits")
	var was: float = b.health
	a.input.fire = true
	a.input.fire2 = true
	await secs(1.0)
	a.input.fire = false
	a.input.fire2 = false
	await secs(0.6)
	check(was - b.health >= Tuning.SHOT_DAMAGE * 8, "both triggers together fire both (%.0f damage in a second)" % (was - b.health))
	a.input.reload = true
	await secs(0.1)
	a.input.reload = false
	check(a.reloads[0] > 0.0 and a.reloads[1] > 0.0, "the reload button fills both")
	# two pods: the right trigger launches from the right
	place(a, Vector3(30, 0, 30), Vector3(30, 3, -200))
	place(b, Vector3(-30, 0, 30), Vector3(-30, 3, -200))
	await secs(0.2)
	b.input.fire = true
	await secs(0.1)
	b.input.fire = false
	check(b.loads == [Tuning.ROCKET_PACK, Tuning.ROCKET_PACK - 1] and main.shots.rockets_flying() == 1, "the right trigger launches a rocket from the right pod")
	check(not b.model._arm[0].visible and not b.model._arm[1].visible, "with a pod on each side it has no arms")
	await secs(2.0)
	# two hammers take turns; a fist is quick and light
	main.show_menu()
	Settings.left = [Mech.HAMMER, Mech.FIST]
	Settings.right = [Mech.HAMMER, Mech.BLASTER]
	await begin(main.Mode.VERSUS)
	a = main.mechs[0]
	b = main.mechs[1]
	check(a.model.heads[0] != null and a.model.heads[1] != null and a.loads == [0, 0], "a hammer on each arm, and nothing to load")
	place(b, Vector3(30, 0, 2), Vector3(30, 0, 30))
	place(a, Vector3(30, 0, 8.5), Vector3(30, 3, -200))
	await secs(0.2)
	a.input.fire = true
	a.input.fire2 = true
	var together := 0
	var swung := [false, false]
	for i in 30:
		await secs(0.02)
		var busy := 0
		for k in 2:
			swung[k] = swung[k] or a.swings[k] >= 0.0
			if a.swings[k] >= 0.0 and a.swings[k] < Tuning.HAMMER_WINDUP + Tuning.HAMMER_STRIKE:
				busy += 1
		together += 1 if busy == 2 else 0
	await secs(0.5)
	a.input.fire = false
	a.input.fire2 = false
	check(together == 0 and swung == [true, true], "both triggers held: the two hammers take turns, so two lunges never add up into one leap")
	check(b.health <= Tuning.HEALTH - Tuning.HAMMER_DAMAGE, "and the first blow lands (%.0f damage)" % (Tuning.HEALTH - b.health))
	await secs(1.0)
	# the fist
	place(a, Vector3(30, 0, 30), Vector3(30, 3, -200))
	place(b, Vector3(30, 0, 6.5), Vector3(30, 3, 200))
	await secs(0.2)
	var before: int = hits.call()
	b.input.fire2 = true
	await secs(0.05)
	b.input.fire2 = false
	await secs(Tuning.FIST_WINDUP + Tuning.FIST_STRIKE + 0.1)
	check(a.health == Tuning.HEALTH and hits.call() == before, "a fist is short: from 23 m away it hits nothing")
	await secs(0.5)
	place(b, Vector3(30, 0, 26.2), Vector3(30, 3, 200))
	await secs(0.2)
	b.input.fire2 = true
	await secs(0.05)
	b.input.fire2 = false
	await secs(Tuning.FIST_WINDUP + Tuning.FIST_STRIKE + 0.15)
	check(is_equal_approx(a.health, Tuning.HEALTH - Tuning.FIST_DAMAGE), "from 3.8 m its jab lands: %.0f damage, far less than a hammer" % (Tuning.HEALTH - a.health))
	await secs(0.6)
	# a fist is solid too
	place(a, Vector3(30, 0, 30), Vector3(30, 3, -200))
	place(b, Vector3(-10.3, 0, -8), Vector3(-200, 3, -8))
	await secs(0.2)
	var inside := 0
	var least := 1.0
	b.input.fire2 = true
	await secs(0.05)
	b.input.fire2 = false
	for i in 30:
		await secs(0.02)
		if b.swings[0] >= 0.0:
			least = minf(least, b.model.stops[0])
			if b._hammer_met(deg_to_rad(b.yaw), 0):
				inside += 1
	check(inside == 0, "punched at a container, the fist never goes into it (it got %.0f%% of the way out)" % (least * 100.0))
	# Tanker: a blaster on the left, a hammer on the right
	main.show_menu()
	Settings.mech[0] = Mech.TANKER
	Settings.left = [Mech.BLASTER, 0]
	Settings.right = [Mech.HAMMER, 3]
	await begin(main.Mode.VERSUS)
	a = main.mechs[0]
	b = main.mechs[1]
	place(b, Vector3(30, 0, 2), Vector3(30, 0, 30))
	place(a, Vector3(30, 0, 9), Vector3(30, 3, -200))
	await secs(0.2)
	check(a.model.mounts[0] != null and a.model.mounts[1] == null and a.model.heads[1] != null and a.pivot(0).x < 30.0, "Tanker with its blaster moved to the left and a hammer on the right")
	a.input.fire2 = true
	await secs(0.3)
	a.input.fire2 = false
	check(a.loads[0] < Tuning.MAGAZINE, "its left trigger fires the blaster")
	was = b.health
	a.input.fire = true
	await secs(0.05)
	a.input.fire = false
	await secs(0.9)
	check(was - b.health >= Tuning.HAMMER_DAMAGE, "and its right trigger swings the hammer, which lands")
	Settings.mech[0] = 0
	Settings.left = [0, 0]
	Settings.right = [3, 3]
	Settings.write()
	main.show_menu()


## How many degrees player 2 (on controller 5) turns in 0.3 s with the stick right over.
func turned() -> float:
	var from: float = main.mechs[1].yaw
	axis(5, JOY_AXIS_RIGHT_X, 1.0)
	await secs(0.3)
	axis(5, JOY_AXIS_RIGHT_X, 0.0)
	await process_frame
	return absf(rad_to_deg(angle_difference(deg_to_rad(from), deg_to_rad(main.mechs[1].yaw))))


## The look sensitivity slider, worked with the D-pad on the settings of a paused match.
func sensitivity() -> void:
	# turned well away from the other mech, so the aim assist doesn't slow it
	main.mechs[1].yaw += 120.0
	var normal: float = await turned()
	main.pause()
	main.menu._go(Menu.Page.SETTINGS)
	var bars: Array = main.menu.find_children("*", "HSlider", true, false)
	check(bars.size() == 2 and bars[1].value == 1.0, "a look sensitivity slider each, starting at 100%")
	bars[1].grab_focus()
	for i in 5:
		button(5, JOY_BUTTON_DPAD_LEFT, true)
		await process_frame
		button(5, JOY_BUTTON_DPAD_LEFT, false)
		await process_frame
	check(is_equal_approx(Settings.look_speed[1], 0.5) and Settings.look_speed[0] == 1.0, "D-pad left turns player 2's down to 50%, and only theirs")
	main.resume()
	var slow: float = await turned()
	check(absf(slow / normal - 0.5) < 0.06, "at 50%% the stick turns half as fast (%.1f and %.1f degrees)" % [normal, slow])
	var hand := PlayerInput.new()
	hand.mouse = Vector2(100, 0)
	var plain := hand.look(0.01, 1.0)
	hand.look_speed = 2.0
	hand.mouse = Vector2(100, 0)
	check(hand.look(0.01, 1.0).is_equal_approx(plain * 2.0), "at 200% the mouse turns twice as fast")
	Settings.read()
	check(is_equal_approx(Settings.look_speed[1], 0.5), "the look sensitivity is remembered")
	Settings.look_speed[1] = Tuning.LOOK_MIN
	Settings.write()
	main.use_settings()
	Settings.read()
	check(is_equal_approx(Settings.look_speed[1], Tuning.LOOK_MIN), "so is the slowest")
	var slowest: float = await turned()
	check(absf(slowest / normal - Tuning.LOOK_MIN) < 0.03, "the slowest still turns, at %d%% of the speed (%.1f degrees)" % [roundi(Tuning.LOOK_MIN * 100.0), slowest])
	Settings.look_speed[1] = 1.0
	Settings.write()
	main.use_settings()


## Degrees from the crosshair to the middle of a mech.
func off_by(m: Mech, foe: Mech) -> float:
	var c := m.camera_transform()
	return rad_to_deg((-c.basis.z).angle_to(foe.chest() - c.origin))


## Does a shot aimed this many metres beside a mech 25 m away hit it?
func beside(a: Mech, b: Mech, side: float) -> bool:
	place(b, Vector3(30, 0, -20), Vector3(30, 0, 30))
	place(a, Vector3(30, 0, 5), b.chest() + Vector3(side, 0, 0))
	await secs(0.1)
	a.input.fire = true
	await secs(0.05)
	a.input.fire = false
	await secs(0.8)
	return b.health < Tuning.HEALTH


## Aim assist: it slows and draws the crosshair, and on MAX near misses curve in.
func assist(a: Mech, b: Mech) -> void:
	var ends := []
	for h in Tuning.AIM_HELPS.size():
		var called: String = Tuning.AIM_HELPS[h].name
		a.input.aim_help = h
		place(b, Vector3(30, 0, -20), Vector3(30, 0, 30))
		place(a, Vector3(30, 0, 5), b.chest())
		a.yaw += 6.5
		var start := off_by(a, b)
		await secs(0.5)
		check(absf(off_by(a, b) - start) < 0.1, "%s: hands off the sticks, the crosshair stays where it is" % called)
		a.input.move = Vector2(0, 0.05)
		await secs(0.2)
		ends.append(off_by(a, b))
		await secs(0.8)
		a.input.move = Vector2.ZERO
	check(ends[0] > 4.0, "OFF does nothing at all (%.1f degrees off)" % ends[0])
	check(ends[1] < ends[0] - 0.2 and ends[2] < ends[1] - 0.2, "LIGHT draws the crosshair in while moving, STRONG more (%.1f and %.1f)" % [ends[1], ends[2]])
	check(a.on_target and off_by(a, b) > 1.0, "it lets go at the edge of the mech instead of locking on its middle")

	# all of these with STRONG and with MAX
	for strong in [2, 3]:
		a.input.aim_help = strong
		a.input.scripted = false
		a.input.pad = 5
		a.input.keyboard = false
		for push in [0.35, 1.0]:
			place(a, Vector3(30, 0, 5), b.chest())
			axis(5, JOY_AXIS_RIGHT_X, push)
			await secs(3.0 if push < 1.0 else 0.4)
			axis(5, JOY_AXIS_RIGHT_X, 0.0)
			await process_frame
			check(not a.on_target and off_by(a, b) > 6.0, "%s: a stick pushed %d%% steers off the mech (%.0f degrees)" % [Tuning.AIM_HELPS[strong].name, push * 100.0, off_by(a, b)])
		var turns := []
		for h in [0, strong]:
			a.input.aim_help = h
			place(a, Vector3(30, 0, 5), b.chest())
			var from := a.yaw
			axis(5, JOY_AXIS_RIGHT_X, 0.5)
			await secs(0.1)
			axis(5, JOY_AXIS_RIGHT_X, 0.0)
			await process_frame
			turns.append(absf(wrapf(a.yaw - from, -180.0, 180.0)))
		check(turns[1] < turns[0] * 0.6, "on a mech the crosshair turns more slowly (%.1f degrees, not %.1f)" % [turns[1], turns[0]])
		a.input.pad = PlayerInput.NO_PAD
		a.input.scripted = true

		# a side dodge still gets away, for a shot already fired and for the crosshair
		for way in [-1, 1]:
			var x := 34.0 if way > 0 else 25.0       # room to dodge into: its right is this side's left
			place(b, Vector3(x, 0, -20), Vector3(x, 0, 30))
			place(a, Vector3(x, 0, 0), b.chest())
			a.input.move = Vector2(0, 0.05)
			a.input.fire = true
			await secs(0.05)
			a.input.fire = false
			await physics_frame
			b.input.dodge = way
			await physics_frame
			b.input.dodge = 0
			await secs(0.4)
			check(not a.on_target and off_by(a, b) > 6.0, "%s: a dodge from 20 m leaves the crosshair behind (%.0f degrees)" % [Tuning.AIM_HELPS[strong].name, off_by(a, b)])
			await secs(0.6)
			check(b.health == Tuning.HEALTH, "and the shot misses")
		a.input.move = Vector2.ZERO

	# forgiving shots: only MAX curves a near miss into the mech
	for h in Tuning.AIM_HELPS.size():
		a.input.aim_help = h
		var most: bool = Tuning.AIM_HELPS[h].catch > 0.0
		for side in [-2.3, 2.3]:
			check(await beside(a, b, side) == most, "%s: a shot passing a metre from the mech %s" % [Tuning.AIM_HELPS[h].name, "curves in" if most else "misses"])
	check(not await beside(a, b, 4.0) and not await beside(a, b, -4.0), "MAX: one passing nearly 3 m away still misses")
	# a mech walking across, 20 m away: how far ahead of it must a shot be aimed to hit?
	var room := []
	for h in [0, 3]:
		var hits := []
		for lead in 13:
			a.input.aim_help = h
			place(b, Vector3(30, 0, -2), Vector3(30, 0, 30))
			place(a, Vector3(25, 0, 18), b.chest())
			b.input.move = Vector2(1, 0)
			await secs(0.4)
			a.look_towards(b.chest() - Vector3(lead * 0.5, 0, 0))
			await secs(0.02)
			a.input.fire = true
			await secs(0.04)
			a.input.fire = false
			await secs(0.7)
			b.input.move = Vector2.ZERO
			if b.health < Tuning.HEALTH:
				hits.append(lead * 0.5)
		room.append(hits)
	check(room[1].size() > room[0].size() and not 0.0 in room[1], "MAX: a walking mech must still be led, but less exactly (%s m ahead, not %s)" % [room[1], room[0]])
	a.input.used_mouse = true
	check(not await beside(a, b, 2.3), "no forgiving shots for the mouse")
	a.input.used_mouse = false
	place(b, Vector3(-14, 0, -20), Vector3(-14, 0, 0))
	for side in [-6.0, -4.5, -3.0, -1.5, 0.0, 1.5, 3.0, 4.5, 6.0]:
		place(a, Vector3(-14, 0, 2), b.chest() + Vector3(side, 0, 0))
		var open: Dictionary = a.ray(a.gun_pivot(), b.chest())
		a.input.fire = true
		await secs(0.05)
		a.input.fire = false
		await secs(0.7)
		if open and open.collider == b:
			b.health = Tuning.HEALTH
	check(b.health == Tuning.HEALTH, "MAX: shots don't curve round cover")


	# never through cover, and never for the mouse
	place(b, Vector3(-14, 0, -20), Vector3(-14, 0, 0))
	place(a, Vector3(-14, 0, 2), b.chest())
	a.yaw += 3.0
	var before := a.yaw
	a.input.move = Vector2(0, 0.05)
	await secs(0.5)
	check(a._help_to == null and a.yaw == before, "a mech behind cover doesn't draw the crosshair")
	place(b, Vector3(30, 0, -20), Vector3(30, 0, 30))
	place(a, Vector3(30, 0, 5), b.chest())
	a.yaw += 4.5
	before = a.yaw
	a.input.used_mouse = true
	await secs(0.5)
	check(a.yaw == before, "aiming with the mouse gets no assist")
	a.input.used_mouse = false
	a.input.move = Vector2.ZERO

	# the menu: a choice each, remembered
	main.pause()
	main.menu._go(Menu.Page.SETTINGS)
	var assist: Button = main.menu.choices["P2 ASSIST"]
	check(assist.get_meta("value").text == "LIGHT", "an aim assist choice each in the settings of a paused match, starting at LIGHT")
	assist.pressed.emit()
	check(Settings.aim_help == [1, 2] and b.input.aim_help == 2 and assist.get_meta("value").text == "STRONG", "player 2 can have more than player 1")
	Settings.read()
	check(Settings.aim_help == [1, 2], "aim assist is remembered")
	Settings.aim_help[1] = 0
	Settings.write()
	main.resume()
	a.input.aim_help = 1
	b.input.aim_help = 1


## Tanker, the mech on tracks: same rules as the Rustback, but it drives, and its tracks stop shots.
func tanker() -> void:
	Settings.mech = [Mech.TANKER, 0]
	main.pads = [3, 5]
	await begin(main.Mode.VERSUS)
	var a: Mech = main.mechs[0]
	var b: Mech = main.mechs[1]
	var model := a.model as TankerModel
	check(model != null and not b.model is TankerModel, "player 1 is a Tanker and player 2 a Rustback")
	check(a.paint == Mech.KINDS[1].paint[0] and b.paint == Mech.KINDS[0].paint[0], "each in its own paint")
	check(a.max_health == b.max_health and a._top_speed() == b._top_speed(), "same health and speed, so the match is fair")
	var eye := b.camera_transform()
	var ahead := eye.basis.inverse() * (a.chest() - eye.origin)
	check(absf(ahead.x) < 0.2 and absf(ahead.y) < 0.2, "the other player starts with the crosshair on its body (%.2f m off)" % Vector2(ahead.x, ahead.y).length())

	# driving: the treads run exactly as far as it drives
	for way in [Vector2(0, 1), Vector2(0, -1), Vector2(1, 0), Vector2(0.7, 0.7)]:
		var start := Vector3(30, 0, 0) if way.y < 0.0 else Vector3(30, 0, 30) if way.x == 0.0 else Vector3(10, 0, 32)
		place(a, start, Vector3(start.x, 3, -30))
		await secs(0.3)
		main.sound.played.clear()
		a.input.move = way
		await secs(0.8)
		var slid := 0.0
		var down := 0
		var off := 0.0
		var spun := 0.0
		var drove := 0.0
		var was := {}
		var wheel: Node3D = model._wheels[0][0][0]
		var turn_was := wheel.rotation.x
		var at_was := a.position
		for i in 60:
			await process_frame
			a._pose(0.0)               # as it will be drawn this frame
			var now := {}
			for side in 2:
				for k in TankerModel.LINKS:
					var p := model.link_at(side, k)
					if p.y < 0.08:
						now[side * 100 + k] = p
						if was.has(side * 100 + k):
							slid += Vector2(p.x - was[side * 100 + k].x, p.z - was[side * 100 + k].z).length()
							down += 1
			was = now
			spun += absf(angle_difference(turn_was, wheel.rotation.x))
			turn_was = wheel.rotation.x
			drove += a.position.distance_to(at_was)
			at_was = a.position
			var tip: Vector3 = model.gun.global_transform * Vector3(0, 0, TankerModel.GUN_BARREL / MechModel.SIZE)
			off = maxf(off, tip.distance_to(a.muzzle()))
		var name := "forwards" if way == Vector2(0, 1) else "backwards" if way.y < 0.0 else "sideways" if way.y == 0.0 else "at a slant"
		var speed := slid / maxf(down, 1.0) * 60.0
		check(down > 600 and speed < 0.1, "Tanker driving %s: a tread on the floor stays put (slides %.3f m/s)" % [name, speed])
		check(absf(spun * 0.336 - drove) < 0.05 * drove and drove > 5.0, "its wheels turn as far as it drives (%.1f of %.1f m)" % [spun * 0.336, drove])
		var going := Vector3(a.velocity.x, 0, a.velocity.z).normalized()
		var points := absf(going.dot(model.global_transform.basis.z))
		check(points > 0.99, "its tracks point the way it drives (%.0f degrees off)" % rad_to_deg(acos(minf(points, 1.0))))
		check(off < 0.2, "shots leave from the front of the blaster (%.2f m off)" % off)
		check(main.sound.played.get("track", 0) > 8 and main.sound.played.get("step", 0) == 0, "tracks clatter, with no footsteps (%d)" % main.sound.played.get("track", 0))
	a.input.move = Vector2.ZERO
	await secs(1.0)
	a._pose(0.0)
	var rest: Vector3 = model.gun.global_transform * Vector3(0, 0, TankerModel.GUN_BARREL / MechModel.SIZE)
	check(rest.distance_to(a.muzzle()) < 0.05, "standing still they match exactly (%.3f m)" % rest.distance_to(a.muzzle()))

	# what a shot hits: the tracks as well as the body, wherever they are
	place(a, Vector3(30, 0, 15), Vector3(30, 3, -30))
	place(b, Vector3(30, 0, -15), Vector3(30, 3, 30))
	await secs(0.5)
	var front := b.ray(Vector3(31.3, 0.5, -10), Vector3(31.3, 0.5, 40))
	check(front and front.collider == a and absf(front.position.z - 13.1) < 0.15, "a shot at the bottom of a track stops on the track (%.1f m in front of the middle)" % ((15.0 - front.position.z) if front else 0.0))
	var over := b.ray(Vector3(31.3, 2.3, -10), Vector3(31.3, 2.3, 13.6))
	check(over.is_empty(), "and one over the slope of the track flies on")
	var wide := b.ray(Vector3(32.2, 1.0, -10), Vector3(32.2, 1.0, 40))
	check(not wide or wide.collider != a, "standing, a shot 2.2 m to one side misses")
	var gun := a.gun_pivot().y
	await duck(a)
	await secs(0.5)
	a._pose(0.0)
	await physics_frame
	check(model._out > TankerModel.SPREAD - 0.01, "crouching, its tracks slide apart")
	check(gun - a.gun_pivot().y > 0.8, "and the body sits down between them (the blaster is %.1f m lower)" % (gun - a.gun_pivot().y))
	rest = model.gun.global_transform * Vector3(0, 0, TankerModel.GUN_BARREL / MechModel.SIZE)
	check(rest.distance_to(a.muzzle()) < 0.05, "shots still leave from the blaster (%.3f m off)" % rest.distance_to(a.muzzle()))
	wide = b.ray(Vector3(32.2, 1.0, -10), Vector3(32.2, 1.0, 40))
	check(wide and wide.collider == a, "now that shot hits the track")
	var own := a.ray(a.gun_pivot(), a.position + Vector3(2.2, 0.1, -0.5))
	check(not own or own.collider != a, "its own shots pass its own tracks")
	var health := a.health
	main.shots.fire(b, Vector3(32.2, 1.0, 0), Vector3(32.2, 1.0, 1), Vector3(32.2, 1.0, 40))
	await secs(0.5)
	check(a.health < health, "a shot that lands on a track hurts (%d health left)" % a.health)
	await duck(a)
	await secs(0.5)
	a._pose(0.0)
	check(model._out < 0.01 and absf(gun - a.gun_pivot().y) < 0.02, "it stands up again as it was")

	# a jump: the tracks tip down at the front and push off the floor (the parent asked for this)
	place(a, Vector3(30, 0, 30), Vector3(30, 3, -30))
	await secs(0.5)
	a.input.jump = true
	await physics_frame
	await physics_frame
	a.input.jump = false
	var tipped := 0.0
	var gap := 0.0             # how far the fronts are off the floor while they can still reach it
	var under := 0.0
	var solid := 0.0
	var pushes := 0
	for i in 90:
		await process_frame
		a._pose(0.0)
		var low := INF
		var nose := INF
		for side in 2:
			for k in TankerModel.LINKS:
				var p := model.link_at(side, k)
				low = minf(low, p.y)
				if (p - a.position).dot(model.global_transform.basis.z) < -1.0:
					nose = minf(nose, p.y)
		under = minf(under, low - 0.048)
		if a.velocity.y > 0.0 and a.position.y > 0.05 and a.position.y < 0.55:
			gap = maxf(gap, absf(nose - 0.048))
			pushes += 1
		if model._kick > tipped:
			tipped = model._kick
			solid = absf(a._parts[0].global_transform.basis.y.angle_to(Vector3.UP) - model._kick)
	check(pushes > 0 and gap < 0.05, "jumping, the fronts of Tanker's tracks stay on the floor as it leaves (%.2f m off)" % gap)
	check(absf(tipped - TankerModel.KICK) < 0.01, "its tracks tip nose-down on the way up (%.0f degrees)" % rad_to_deg(tipped))
	check(solid < 0.01, "and what stops a shot tips with them")
	check(under > -0.03, "no part of a track goes under the floor (%.2f m)" % under)
	check(a.is_on_floor() and model._kick == 0.0, "it lands with its tracks flat")
	a.input.dodge = 1
	await physics_frame
	a.input.dodge = 0
	tipped = 0.0
	for i in 60:
		await process_frame
		tipped = maxf(tipped, model._kick)
	check(a.is_on_floor() and tipped == 0.0, "a dodge keeps them flat")

	await cover_clear(a, b)
	await mechs_apart(a, b)

	# two Tankers
	main.show_menu()
	Settings.mech[1] = Mech.TANKER
	await begin(main.Mode.VERSUS)
	check(main.mechs[0].kind == 1 and main.mechs[1].kind == 1 and main.mechs[0].paint != main.mechs[1].paint, "two Tankers get different paint")
	# against the computer, whose mechs stay Rustbacks
	main.show_menu()
	main.pads = []
	await begin(main.Mode.COMPUTER)
	check(main.mechs[0].kind == 1 and main.mechs[1].kind == 0, "1 player: a Tanker against the computer's Rustbacks")
	check(main.mechs[0].paint == Mech.KINDS[1].paint[0], "in its own paint")
	main.show_menu()
	Settings.mech = [0, 0]
	Settings.write()


## How far a spot is inside a piece of cover or beyond the wall (metres; 0 = outside).
func buried(p: Vector3) -> float:
	var deep := maxf(maxf(absf(p.x) - Arena.HALF.x, absf(p.z) - Arena.HALF.y), 0.0) if p.y < Arena.WALL_HIGH else 0.0
	for c in main.arena.cover:
		var side := minf(c[1].x / 2.0 - absf(p.x - c[0].x), c[1].z / 2.0 - absf(p.z - c[0].z))
		if p.y < c[1].y:
			deep = maxf(deep, side)
	return deep


## The deepest any corner of Tanker's tracks is inside cover, as they are drawn this frame.
func tracks_in(m: Mech) -> float:
	m._pose(0.0)
	var deep := 0.0
	for i in 2:
		for x in [-0.42, 0.42]:
			for z in [-1.9, 0.0, 1.9]:
				deep = maxf(deep, buried(m.model.solid_at(i) * Vector3(x, 0.4, z)))
	return deep


## The deepest any piece of a mech (hull, arms, gun, legs: the corners of each) is inside cover, as drawn this frame.
func parts_in(m: Mech) -> float:
	m._pose(0.0)
	var deep := 0.0
	for bit: Array in m.model._hull_bits + m.model._leg_bits:
		for corner: Vector3 in bit[1]:
			deep = maxf(deep, buried(bit[0].global_transform * corner))
	return deep


## How deep a spot is inside one stiff piece of a mech (metres; 0 = outside). `bit` is [piece, its corners].
func inside_bit(p: Vector3, bit: Array) -> float:
	var to: Transform3D = bit[0].global_transform
	var q: Vector3 = to.affine_inverse() * p
	var lo := Vector3.INF
	var hi := -Vector3.INF
	for corner: Vector3 in bit[1]:
		lo = lo.min(corner)
		hi = hi.max(corner)
	var deep := INF
	for k in 3:
		deep = minf(deep, minf(q[k] - lo[k], hi[k] - q[k]) * to.basis[k].length())
	return maxf(deep, 0.0)


## How deep a spot is inside one of Tanker's tracks (a triangle seen from the side).
func inside_track(p: Vector3, m: Mech, i: int) -> float:
	var q: Vector3 = m.model.solid_at(i).affine_inverse() * p
	var top := lerpf(2.45, 0.85, clampf(absf(q.z - 0.15) / 1.65, 0.0, 1.0))
	return maxf(minf(minf(0.42 - absf(q.x), 1.9 - absf(q.z)), top - q.y), 0.0)


## The corners of every piece of a mech as it is drawn this frame, tracks and all.
func corners_of(m: Mech) -> Array:
	var all := []
	for bit: Array in m.model._hull_bits + m.model._leg_bits:
		for corner: Vector3 in bit[1]:
			all.append(bit[0].global_transform * corner)
	if m.model is TankerModel:
		for i in 2:
			for x in [-0.42, 0.42]:
				for at in [Vector2(-1.9, 0.05), Vector2(-1.9, 0.8), Vector2(1.9, 0.05), Vector2(1.9, 0.8), Vector2(0.15, 2.4)]:
					all.append(m.model.solid_at(i) * Vector3(x, at.y, at.x))
	return all


## The deepest any piece of one mech is inside any piece of the other, as they are drawn this frame.
func overlap(m: Mech, n: Mech) -> float:
	m._pose(0.0)
	n._pose(0.0)
	var deep := 0.0
	for pair: Array in [[m, n], [n, m]]:
		for p: Vector3 in corners_of(pair[0]):
			for bit: Array in pair[1].model._hull_bits + pair[1].model._leg_bits:
				deep = maxf(deep, inside_bit(p, bit))
			if pair[1].model is TankerModel:
				for i in 2:
					deep = maxf(deep, inside_track(p, pair[1], i))
	return deep


## Two mechs never overlap (a is a Tanker, b a Rustback): each shoves the other's parts out, and neither can push
## the other about.
func mechs_apart(a: Mech, b: Mech) -> void:
	var heard := func(what: String) -> int: return main.sound.played.get(what, 0)
	var mid := Vector3(-24, 0, -29)          # open deck, 9 m from any cover
	for pair: Array in [[b, a, "the Rustback", "Tanker"], [a, b, "Tanker", "the Rustback"]]:
		var mover: Mech = pair[0]
		var still: Mech = pair[1]
		var worst := 0.0
		var moved := 0.0
		var knocks := 0
		# into it from the front, the side, behind and at a slant, walking and sprinting
		for from: Vector3 in [Vector3(0, 0, -9), Vector3(9, 0, 0), Vector3(0, 0, 9), Vector3(-7, 0, -6), Vector3(6, 0, 7)]:
			for fast in 2:
				main.time_left = 80.0
				# the mover first, and a moment before the other: a mech put on the spot another has only just
				# left is thrown onto its head
				place(mover, mid + from, mid + Vector3(0, 3, 0))
				await secs(0.05)
				# the one standing still looks over the other's head: with the other mech under its crosshair its gun
				# swings round to it, and a gun that swings into a mech moves its own mech back, which is right
				# but not what this measures
				place(still, mid, mid + Vector3(0, 30, -30))
				place(mover, mid + from, mid + Vector3(0, 3, 0))
				await secs(0.1)
				main.sound.played.clear()
				mover.input.move = Vector2(0.15, 1)
				mover.input.sprint = fast == 1
				for i in 70:
					await process_frame
					worst = maxf(worst, overlap(mover, still))
				mover.input.move = Vector2.ZERO
				mover.input.sprint = false
				moved = maxf(moved, still.position.distance_to(mid))
				knocks += heard.call("bash_plate") + heard.call("tap_plate")
		check(worst < 0.12, "%s walking and sprinting into %s from five sides: no part of one is inside the other (%.2f m)" % [pair[2], pair[3], worst])
		check(moved < 0.05, "and %s is not pushed about (%.2f m)" % [pair[3], moved])
		check(knocks == 10, "each bump is heard once, as steel plate (%d of 10)" % knocks)
		# standing against it and turning right round
		worst = 0.0
		for i in 120:
			mover.yaw = wrapf(mover.yaw + 3.0, -180.0, 180.0)
			await process_frame
			worst = maxf(worst, overlap(mover, still))
		check(worst < 0.12, "%s turning right round against %s: still apart (%.2f m)" % [pair[2], pair[3], worst])
	# Tanker crouching right beside the Rustback: its tracks slide out and shove it away, not into the legs
	main.time_left = 80.0
	place(b, mid, mid + Vector3(0, 3, -30))
	place(a, mid + Vector3(3.2, 0, 0), mid + Vector3(3.2, 3, -30))
	await secs(0.3)
	await physics_frame
	a.input.duck = true
	await physics_frame
	a.input.duck = false
	var deep := 0.0
	for i in 60:
		await process_frame
		deep = maxf(deep, overlap(a, b))
	check(a.ducking and (a.model as TankerModel)._out > TankerModel.SPREAD - 0.01 and deep < 0.12 and a.position.x > mid.x + 3.6, "Tanker crouching beside the Rustback slides away as its tracks slide out (%.2f m in, now %.1f m apart)" % [deep, a.position.x - mid.x])
	# two that walk at each other a little off centre slip past, as they always have
	place(a, mid + Vector3(0, 0, -9), mid + Vector3(0.8, 3, 30))
	place(b, mid + Vector3(0.8, 0, 7), mid + Vector3(0, 3, -60))
	await secs(0.1)
	a.input.move = Vector2(0, 1)
	b.input.move = Vector2(0, 1)
	deep = 0.0
	for i in 120:
		await process_frame
		deep = maxf(deep, overlap(a, b))
	a.input.move = Vector2.ZERO
	b.input.move = Vector2.ZERO
	check(deep < 0.12 and a.position.z > b.position.z + 4.0, "walking at each other a little off centre, they glance off and pass (%.2f m in, %.1f m past)" % [deep, a.position.z - b.position.z])
	place(a, Vector3(30, 0, 20), Vector3(30, 3, 0))
	place(b, Vector3(30, 0, 30), Vector3(30, 3, 0))


## Cover shoves a mech whose parts reach past its round body (a is a Tanker, b a Rustback), and bumps are heard.
func cover_clear(a: Mech, b: Mech) -> void:
	var model := a.model as TankerModel
	# the tall stack of containers: its west side is the plane x = -15.8, from z = -12.5 to -3.5
	main.time_left = 80.0
	place(b, Vector3(-30, 0, 30), Vector3(-30, 3, 0))       # out of the way
	place(a, Vector3(-19, 0, -3.5), Vector3(-19, 3, -30))
	await secs(0.2)
	a.input.move = Vector2(0.6, 1)            # along the stack, leaning on it
	var deep := 0.0
	for i in 30:
		await process_frame
		deep = maxf(deep, tracks_in(a))
	a.input.move = Vector2.ZERO
	await secs(0.5)
	check(a.position.x > -17.9 and a.position.z < -5.5 and a.position.z > -10.5 and deep < 0.05, "Tanker drives along cover with its body against it and its tracks outside (%.2f m in)" % deep)
	var was := a.position
	await physics_frame
	a.input.duck = true
	await physics_frame
	a.input.duck = false
	deep = 0.0
	for i in 60:
		await process_frame
		deep = maxf(deep, tracks_in(a))
	check(a.ducking and model._out > TankerModel.SPREAD - 0.01, "crouched beside cover its tracks still slide all the way out")
	check(deep < 0.05, "and never into the cover (%.2f m in)" % deep)
	check(a.position.x < -18.37 and a.position.x > -18.7 and absf(was.z - a.position.z) < 0.05, "the cover slides Tanker aside to make room (%.2f m)" % (was.x - a.position.x))
	# turning the hull to face the cover leaves the tracks where they are
	var legs := a._legs
	was = a.position
	a.yaw -= 90.0
	deep = 0.0
	for i in 60:
		await process_frame
		deep = maxf(deep, tracks_in(a))
	check(absf(angle_difference(legs, a._legs)) < 0.2 and a.position.distance_to(was) < 0.02 and deep < 0.05, "standing by cover, its tracks don't turn into it when the hull turns")
	# driving straight at cover from four sides, standing and crouched
	deep = 0.0
	for from: Vector3 in [Vector3(-21, 0, -8), Vector3(-14, 0, -18), Vector3(8, 0, 4), Vector3(26, 0, 10), Vector3(30, 0, -10)]:
		var to := Vector3(-14, 3, -8) if from.x < 0.0 else Vector3(8, 3, -3) if from.x < 20.0 else Vector3(60, 3, from.z)
		for low in 2:
			place(a, from, to)
			if low == 1:
				await duck(a)
			a.input.move = Vector2(0.4, 1)
			for i in 70:
				await process_frame
				deep = maxf(deep, tracks_in(a))
			a.input.move = Vector2.ZERO
	check(deep < 0.08, "driving into containers, a barrier and the wall, standing and crouched: its tracks stay out (%.2f m in)" % deep)
	# no room: between two barriers 4.3 m apart the tracks can't slide out, so it stands back up
	place(a, Vector3(6.25, 0, -5.75), Vector3(30, 3, -5.75))
	await secs(0.2)
	await physics_frame
	a.input.duck = true
	await physics_frame
	a.input.duck = false
	deep = 0.0
	for i in 60:
		await process_frame
		deep = maxf(deep, tracks_in(a))
	check(not a.ducking and deep < 0.08 and a.position.distance_to(Vector3(6.25, 0, -5.75)) < 0.3, "where there is no room to crouch it stands back up (%.2f m in)" % deep)
	# in the open nothing has changed
	place(a, Vector3(30, 0, 30), Vector3(30, 3, 0))
	await duck(a)
	await secs(0.3)
	check(a.ducking and a.position.distance_to(Vector3(30, 0, 30)) < 0.01, "in the open a crouch moves nothing")
	place(a, Vector3(30, 0, 20), Vector3(30, 3, 0))

	# every part of both mechs: the Rustback's shoulders, arms, gun and striding legs all reach past its round body
	for m: Mech in [b, a]:
		main.time_left = 80.0
		var worst := 0.0
		var off := 0.0
		var out: float = Mech.KINDS[m.kind].radius + 0.05
		for look: Vector3 in [Vector3(0, 0, -30), Vector3(12, 0, -12), Vector3(30, 0, 0), Vector3(0, 0, 30), Vector3(12, 0, 12)]:
			for fast in 2:
				place(m, Vector3(-15.8 - out - 3.0, 0, -8), Vector3(-15.8 - out - 3.0, 4, -8) + look)
				await secs(0.1)
				m.input.move = Vector2(side_of(m).x, -side_of(m).z)
				m.input.sprint = fast == 1
				for i in 60:
					await process_frame
					worst = maxf(worst, parts_in(m))
					off = maxf(off, (m.model.gun.global_transform * Vector3(0, 0, m.model.barrel / MechModel.SIZE)).distance_to(m.muzzle()))
				m.input.move = Vector2.ZERO
				m.input.sprint = false
		var who := "Tanker" if m == a else "the Rustback"
		check(worst < 0.12, "walking and sprinting into the tall containers, facing five ways: no part of %s goes in (%.2f m)" % [who, worst])
		check(off < 0.02, "and shots still start at the tip of its gun (%.3f m off)" % off)
		# standing against them and turning all the way round
		worst = 0.0
		for i in 120:
			m.yaw = wrapf(m.yaw + 3.0, -180.0, 180.0)
			await process_frame
			worst = maxf(worst, parts_in(m))
		check(worst < 0.12, "turning right round beside them: no part of %s goes in (%.2f m)" % [who, worst])
		# crouched against a low barrier (its hull is lower than the top of it then)
		place(m, Vector3(8, 0, 2), Vector3(8, 3, -30))
		await duck(m)
		m.input.move = Vector2(0, 1)
		worst = 0.0
		for i in 70:
			await process_frame
			worst = maxf(worst, parts_in(m))
		m.input.move = Vector2.ZERO
		check(worst < 0.12, "crouched, walking into a barrier: no part of %s goes in (%.2f m)" % [who, worst])
		place(m, Vector3(30, 0, 30 if m == b else 20), Vector3(30, 3, 0))
	# standing, the Rustback's arms are above a 2 m barrier, so it still walks right up to one
	place(b, Vector3(8, 0, 2), Vector3(8, 3, -30))
	b.input.move = Vector2(0, 1)
	await secs(1.2)
	b.input.move = Vector2.ZERO
	await secs(0.3)
	check(absf(b.position.z - (-2.4 + 1.3)) < 0.12, "standing, it still walks right up to a low barrier (%.2f m from it)" % (b.position.z + 2.4))

	# bumps are heard: what it sounds like depends on what was hit and how hard
	main.time_left = 80.0
	var heard := func(what: String) -> int: return main.sound.played.get(what, 0)
	main.sound.listeners = [b]
	for bump: Array in [["sprinting into a container", Vector3(-22, 0, -8), Vector3(1, 0, 0), true, "bash_metal"], ["crouched, into a container", Vector3(-22, 0, -8), Vector3(1, 0, 0), false, "tap_metal"],
			["sprinting into a barrier", Vector3(8, 0, 4), Vector3(0, 0, -1), true, "bash_stone"], ["sprinting into the wall", Vector3(28, 0, -8), Vector3(1, 0, 0), true, "bash_plate"]]:
		place(b, bump[1], bump[1] + bump[2] * 30.0 + Vector3(0, 3, 0))
		if not bump[3]:
			await duck(b)
		main.sound.played.clear()
		b.input.move = Vector2(0, 1)
		b.input.sprint = bump[3]
		await secs(1.5)
		b.input.move = Vector2.ZERO
		b.input.sprint = false
		var others := 0
		for k: String in main.sound.played:
			if (k.begins_with("bash_") or k.begins_with("tap_")) and k != bump[4]:
				others += main.sound.played[k]
		check(heard.call(bump[4]) == 1 and others == 0, "%s is heard once, as %s (%d, %d others)" % [bump[0], bump[4], heard.call(bump[4]), others])
		await secs(0.3)
	# sliding along a container scrapes; walking in the open makes neither sound
	place(b, Vector3(-17.5, 0, -4), Vector3(-17.5, 3, -30))
	main.sound.played.clear()
	b.input.move = Vector2(0.5, 1)
	await secs(0.8)
	b.input.move = Vector2.ZERO
	check(heard.call("scrape_metal") >= 2 and heard.call("scrape_metal") <= 5, "sliding along a container scrapes (%d times in 0.8 s)" % heard.call("scrape_metal"))
	place(a, Vector3(-30, 0, 30), Vector3(-30, 3, 0))      # out of its way
	place(b, Vector3(30, 0, 30), Vector3(30, 3, 0))
	main.sound.played.clear()
	b.input.move = Vector2(0, 1)
	await secs(1.0)
	b.input.move = Vector2.ZERO
	var bumps := 0
	for k: String in main.sound.played:
		if k.begins_with("bash_") or k.begins_with("tap_") or k.begins_with("scrape_"):
			bumps += main.sound.played[k]
	check(bumps == 0, "in the open there is nothing to bump (%d sounds)" % bumps)
	main.sound.listeners = main.mechs.duplicate()
	place(b, Vector3(30, 0, 30), Vector3(30, 3, 0))


## The stick that walks a mech east (towards the tall containers' west side).
func side_of(m: Mech) -> Vector3:
	return Basis(Vector3.UP, deg_to_rad(m.yaw)).inverse() * Vector3.RIGHT


func _run() -> void:
	Settings.path = "user://test_settings_%d.cfg" % OS.get_process_id()      # never the real one; its own, so two runs at once don't clash
	DirAccess.remove_absolute(Settings.path)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	check(main.state == main.State.MENU, "starts on the menu")

	main.start(main.Mode.VERSUS)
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
		a.input.used_mouse = true        # no aim assist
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
	check(b.health == Tuning.HEALTH, "aiming 4 m to the side misses, even with aim assist")
	# aiming beside a mech (to lead it): the shot crosses the crosshair at that mech's distance
	for side in [-2.5, 2.5]:
		var beside: Vector3 = b.global_position + Mech.CHEST + Vector3(side, 0, 0)
		place(a, Vector3(30, 0, 5), beside)
		a.input.used_mouse = true
		await secs(0.1)
		var line := (a.aim_point - a.gun_pivot()).normalized()
		var off: float = (beside - a.gun_pivot()).cross(line).length()
		check(off < 0.2, "aimed 2.5 m to the %s of a mech, the shot passes through the crosshair there (%.1f m off)" % ["left" if side < 0 else "right", off])
		a.input.fire = true
		await secs(0.05)
		a.input.fire = false
		await secs(1.0)
		check(b.health == Tuning.HEALTH, "and misses the mech")
	a.input.used_mouse = false
	# a side-step dodges a shot, even with aim assist
	place(a, Vector3(30, 0, 8), b.global_position + Mech.CHEST)
	await secs(0.1)
	b.input.move = Vector2(-1, 0)          # into the open: a container is close by on its other side
	a.input.fire = true
	await secs(0.05)
	a.input.fire = false
	await secs(1.0)
	b.input.move = Vector2.ZERO
	check(b.health == Tuning.HEALTH, "side-stepping dodges a shot from 28 m")

	main.time_left = Tuning.ROUND_TIME      # these take a while: the round must not end under them
	await assist(a, b)
	main.time_left = Tuning.ROUND_TIME

	await rockets(a, b)
	main.time_left = Tuning.ROUND_TIME

	await max_effects(a, b)
	main.time_left = Tuning.ROUND_TIME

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

	# what you see is what stops a shot: no picture of cover sticks out of its solid box
	var worst := 0.0
	for body: Node3D in main.arena._solid:
		if absf(body.position.x) < Arena.HALF.x and absf(body.position.z) < Arena.HALF.y:
			var box: Vector3 = body.get_child(0).shape.size
			var seen: AABB = main.arena._solid[body].mesh.get_aabb()
			for i in 3:
				worst = maxf(worst, maxf(absf(seen.position[i] + box[i] / 2.0), absf(seen.end[i] - box[i] / 2.0)))
	check(worst < 0.06, "every piece of cover fills its solid box and stays inside it (%.2f m out)" % worst)
	# over the wall: a shot flies out to sea, a mech stays on the deck
	place(a, Vector3(30, 0, 0), Vector3(36.5, 5.4, 0))
	a.input.used_mouse = true
	await secs(0.1)
	a.input.fire = true
	await secs(0.05)
	a.input.fire = false
	await secs(0.5)
	check(main.shots.live_count() > 0, "a shot over the wall keeps going")
	place(a, Vector3(34, 4, 0), Vector3(60, 5, 0))
	a.input.move = Vector2(0, 1)
	a.velocity.y = 17.0
	await secs(1.5)
	a.input.move = Vector2.ZERO
	check(a.position.x < Arena.HALF.x and a.position.y < 0.1, "a mech can't jump over the wall")

	# ammo: a magazine lasts 6 to 7 seconds of firing, then nothing until the reload button is pressed
	place(a, Vector3(30, 0, 30), Vector3(30, 3, 41))
	var fired_before: int = main.sound.played.get("shot", 0)
	var clicks_before: int = main.sound.played.get("empty", 0)
	a.input.fire = true
	var lasted := 0.0
	while a.ammo > 0 and lasted < 10.0:
		await physics_frame
		lasted += 1.0 / 120.0
	check(lasted > 6.0 and lasted < 7.0, "a magazine of %d shots lasts %.1f s of firing" % [Tuning.MAGAZINE, lasted])
	await secs(3.0)
	check(a.ammo == 0 and a.reload_left == 0.0, "empty, it doesn't reload by itself")
	check(main.sound.played.shot - fired_before == Tuning.MAGAZINE and main.sound.played.get("empty", 0) - clicks_before == 1, "it fires no more, and clicks once")
	a.input.reload = true
	await secs(0.05)
	a.input.reload = false
	await secs(Tuning.RELOAD_TIME - 0.2)
	check(a.reload_left > 0.0 and main.sound.played.shot - fired_before == Tuning.MAGAZINE, "it can't fire while it reloads")
	check(a._tips[1] > 0.0, "and the barrel tips up")
	await secs(0.3)
	check(a.ammo > Tuning.MAGAZINE - 4 and main.sound.played.shot - fired_before > Tuning.MAGAZINE, "then it is full and fires again")
	a.input.fire = false
	for i in 3:
		a.ammo = 5
		a.input.reload = true
		await secs(0.05)
		a.input.reload = false
		await secs(Tuning.RELOAD_TIME)
	check(a.ammo == Tuning.MAGAZINE, "it can reload before it is empty, as often as it likes")
	a.input.reload = true
	await secs(0.05)
	a.input.reload = false
	check(a.reload_left == 0.0, "a full magazine isn't reloaded")
	a.ammo = 0
	place(a, Vector3(30, 0, 30), Vector3(30, 3, 41))
	check(a.ammo == Tuning.MAGAZINE, "a new round starts with a full magazine")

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
	for s in ["jump", "land", "step", "shot", "hit", "hit_cover", "reload", "loaded", "empty", "knock_out", "count", "go", "round_won"]:
		check(heard.get(s, 0) > 0, "sound played: %s (%d times)" % [s, heard.get(s, 0)])
	# 9 m walked in a second is about three footsteps
	main.show_menu()
	await begin(main.Mode.VERSUS)
	place(main.mechs[0], Vector3(30, 0, 30), Vector3(30, 3, 0))
	main.sound.played.clear()
	main.mechs[0].input.move = Vector2(0, 1)
	await secs(2.0)
	main.mechs[0].input.move = Vector2.ZERO
	var steps: int = main.sound.played.get("step", 0)
	check(steps >= 5 and steps <= 8, "footsteps match the legs (%d in 2 s)" % steps)
	await looks(main.mechs[0])
	await bursts(main.mechs[0], main.mechs[1])
	await crouches(main.mechs[0], main.mechs[1])

	# draw
	await begin(main.Mode.VERSUS)
	main.time_left = 0.05
	await secs(0.3)
	check(main.state == main.State.ROUND_END and main.wins == [0, 0], "equal health is a draw and nobody scores")

	# controllers
	main.show_menu()
	main.pads = [3, 5]
	main._order = [3, 5]
	main.start(main.Mode.VERSUS)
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
	Settings.invert_y[1] = false
	Settings.write()
	main.use_settings()
	tilt = main.mechs[1].pitch
	await secs(0.1)
	check(main.mechs[1].pitch > tilt, "normal: stick up looks up")
	axis(5, JOY_AXIS_RIGHT_Y, 0.0)
	Settings.read()
	check(Settings.invert_y == [true, false], "each player's choice is remembered")
	await sensitivity()
	check(main.shots.live_count() > 0 and main.mechs[1].ammo < Tuning.MAGAZINE and main.mechs[0].ammo == Tuning.MAGAZINE, "RT fires")
	for x in [JOY_AXIS_LEFT_Y, JOY_AXIS_RIGHT_X, JOY_AXIS_TRIGGER_RIGHT]:
		axis(5, x, 0.0)
	await secs(0.5)
	# each trigger works its own side, and a click of the left stick sprints until the stick is let go
	axis(5, JOY_AXIS_TRIGGER_LEFT, 1.0)
	await secs(0.1)
	axis(5, JOY_AXIS_TRIGGER_LEFT, 0.0)
	check(main.mechs[1].rockets == Tuning.ROCKET_PACK - 1 and main.mechs[0].rockets == Tuning.ROCKET_PACK, "LT fires a rocket, for that player only")
	axis(5, JOY_AXIS_LEFT_Y, -1.0)
	await secs(0.4)
	check(not main.mechs[1].sprinting, "(walking)")
	button(5, JOY_BUTTON_LEFT_STICK, true)
	await secs(0.1)
	button(5, JOY_BUTTON_LEFT_STICK, false)
	await secs(0.4)
	check(main.mechs[1].sprinting and not main.mechs[0].sprinting, "a click of the left stick sprints, without holding it")
	axis(5, JOY_AXIS_LEFT_Y, 0.0)
	await secs(0.3)
	axis(5, JOY_AXIS_LEFT_Y, -1.0)
	await secs(0.3)
	check(not main.mechs[1].sprinting, "letting the stick go ends the sprint")
	axis(5, JOY_AXIS_LEFT_Y, 0.0)
	await secs(2.0)
	for side in [[JOY_BUTTON_RIGHT_SHOULDER, 1.0, "RB dodges right"], [JOY_BUTTON_LEFT_SHOULDER, -1.0, "LB dodges left"]]:
		button(3, side[0], true)
		await secs(0.1)
		var sideways: Vector3 = Basis(Vector3.UP, deg_to_rad(main.mechs[0].yaw)).inverse() * main.mechs[0].velocity
		check(main.mechs[0].dodging and sideways.x * side[1] > 20.0, side[2])
		button(3, side[0], false)
		await secs(1.0)
	button(3, JOY_BUTTON_A, true)
	await secs(0.15)
	check(main.mechs[0].velocity.y > 1.0, "A jumps")
	button(3, JOY_BUTTON_A, false)
	await secs(1.0)
	button(3, JOY_BUTTON_B, true)
	await secs(0.3)
	check(main.mechs[0].ducking and not main.mechs[1].ducking, "B crouches, and holding it doesn't stand up again")
	button(3, JOY_BUTTON_B, false)
	main.mechs[0].ammo = 3
	main.mechs[1].ammo = 3
	button(3, JOY_BUTTON_X, true)
	await secs(0.1)
	check(main.mechs[0].reload_left > 0.0 and main.mechs[1].reload_left == 0.0, "X reloads, for that player only")
	button(3, JOY_BUTTON_X, false)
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
	main.start(main.Mode.VERSUS)
	check(main.mechs[0].input.pad == -1 and main.mechs[0].input.keyboard and main.mechs[1].input.pad == 4, "one controller: player 2 has it, player 1 the keyboard")

	# 1 player against the computer
	main.pads = []
	Brain.rng.seed = 7            # the computer's dice: the same fight every test run
	Settings.opponents = 1
	Settings.skill = 1
	main.start(main.Mode.COMPUTER)
	var me: Mech = main.mechs[0]
	var foe: Mech = main.mechs[1]
	var brain: Brain = main.brains[0]
	me.input.scripted = true
	check(main.views.size() == 1 and main.mechs.size() == 2 and me.cam == Tuning.CAM_SOLO, "1 player: one full-screen view and one opponent")
	check(foe.max_health == Tuning.HEALTH and foe.health == Tuning.HEALTH, "one opponent has the same health as the player")
	await secs(Tuning.COUNTDOWN - 0.2)
	check(foe.position.distance_to(Arena.SPAWNS[1]) < 0.3 and main.shots.live_count() == 0, "the computer waits for the countdown")
	check(not brain.sees, "the start spots are hidden from each other")
	var took := 0.0
	var fastest := 0.0
	var was_yaw := foe.yaw
	while me.health == me.max_health and took < 20.0:
		await physics_frame
		took += 1.0 / 120.0
		fastest = maxf(fastest, absf(wrapf(foe.yaw - was_yaw, -180.0, 180.0)) * 120.0)
		was_yaw = foe.yaw
	check(me.health < me.max_health, "it walks round the cover and hits a player who stands still (%.1f s)" % took)
	check(fastest <= Tuning.TURN_SPEED.x * brain.skill.turn + 1.0, "it turns no faster than a player can (%d degrees a second)" % fastest)
	# hurt badly, it goes behind cover
	foe.take_hit(foe.max_health * Tuning.AI_HIDE_HURT + 1.0, me)
	took = 0.0
	while took < 8.0 and not (brain.hide_at != null and foe.position.distance_to(brain.hide_at) < 1.2):
		await physics_frame
		took += 1.0 / 120.0
	check(brain.mode == Brain.Mode.HIDE and brain.hide_at != null and brain.hidden_at(foe.position), "hurt, it goes behind cover (%.1f s)" % took)
	await secs(Tuning.AI_HIDE_TIME + 4.0)
	check(brain.mode == Brain.Mode.FIGHT, "then it comes back out to fight")
	took = 0.0
	while main.state == main.State.FIGHT and took < 60.0:
		await physics_frame
		took += 1.0 / 120.0
	check(main.wins == [0, 1] and main.message == "THE COMPUTER WINS THE ROUND", "a knocked-out player loses the round")
	# easy is easier than hard: hits on a player who keeps side-stepping, in 8 seconds
	var hurt := []
	var launched := []
	for level in [0, 2]:
		launched.append(-main.sound.played.get("rocket", 0))
		Settings.skill = level
		await begin(main.Mode.COMPUTER)
		main.brains[0].tactic = Tuning.TACTICS[0]                        # the same tactic for both
		place(main.mechs[0], Vector3(6, 0, 34), Vector3(6, 3, 0))        # open floor, clear of the walls
		place(main.mechs[1], Vector3(24, 0, 14), Vector3(6, 3, 34))
		for i in 960:
			main.mechs[0].input.move.x = 1.0 if i % 360 < 180 else -1.0
			await physics_frame
		hurt.append(main.mechs[0].max_health - main.mechs[0].health)
		launched[-1] += main.sound.played.get("rocket", 0)
	check(hurt[0] < hurt[1], "EASY hurts a side-stepping player less than HARD (%d and %d damage in 8 s)" % hurt)
	check(launched[1] > 0 and launched[0] <= launched[1], "the computer fires rockets too, more of them on HARD (%d and %d in 8 s)" % launched)
	# the computer reloads too: empty on every level, and out of sight before that on NORMAL and HARD
	for level in 3:
		Settings.skill = level
		await begin(main.Mode.COMPUTER)
		me = main.mechs[0]
		foe = main.mechs[1]
		brain = main.brains[0]
		place(me, Vector3(6, 0, 34), Vector3(6, 3, 0))
		place(foe, Vector3(24, 0, 14), Vector3(6, 3, 34))
		await secs(0.3)
		foe.ammo = 0
		await secs(0.1)
		check(foe.reload_left > 0.0 and (brain.mode == Brain.Mode.HIDE) == Tuning.SKILLS[level].hides,
			"%s: empty, it reloads%s" % [Tuning.SKILLS[level].name, " behind cover" if Tuning.SKILLS[level].hides else " where it stands"])
		await secs(Tuning.RELOAD_TIME)
		check(foe.ammo > Tuning.MAGAZINE - 4 and not brain._dry, "and it can fire again")
		foe.ammo = 5
		brain._unseen_for = 9.0
		brain.sees = false
		brain._reload()
		check(foe.input.reload == (level > 0), "out of sight with 5 shots left, it %s" % ("tops up" if level > 0 else "doesn't think of reloading"))
	# tactics: dealt at random, all different, and the group spreads out
	Settings.opponents = 3
	Settings.skill = 0
	main.start(main.Mode.COMPUTER)
	me = main.mechs[0]
	me.input.scripted = true
	var names := func() -> Array:
		return main.brains.map(func(b): return b.tactic.name)
	var dealt: Array = names.call()
	check(dealt[0] != dealt[1] and dealt[1] != dealt[2] and dealt[0] != dealt[2], "three opponents get three different tactics (%s)" % ", ".join(dealt))
	var deals := {}
	for i in 8:
		Brain.deal(main.brains)
		deals[", ".join(names.call())] = true
	check(deals.size() > 1, "and not the same ones every round (%d different deals in 8)" % deals.size())
	# three different fights, with a player who stands still: how close the nearest two opponents
	# are, and how far round the player the group reaches, from 9 to 17 seconds in
	for dice in [1, 4, 7]:
		Brain.rng.seed = dice
		main.start(main.Mode.COMPUTER)
		me = main.mechs[0]
		me.input.scripted = true
		await secs(Tuning.COUNTDOWN + 9.0)
		var gap := 0.0
		var round_ := 0.0
		var bunched := 0.0
		for i in 960:
			await physics_frame
			var nearest := 99.0
			var widest := 0.0
			for x: Mech in main.mechs.slice(1):
				for y: Mech in main.mechs.slice(1):
					if x != y:
						nearest = minf(nearest, x.position.distance_to(y.position))
						widest = maxf(widest, rad_to_deg((x.position - me.position).angle_to(y.position - me.position)))
			gap += nearest / 960.0
			round_ += widest / 960.0
			bunched += (100.0 / 960.0) if nearest < 5.0 else 0.0
		check(main.state == main.State.FIGHT and gap > 8.0 and bunched < 25.0 and round_ > 40.0,
			"%s: they spread out instead of bunching (nearest two %.0f m apart, within 5 m %d%% of the time, %d degrees round the player)" % [", ".join(names.call()), gap, bunched, round_])
	# where each kind likes to fight, against a player in the middle who looks one way
	var kept := {}
	for kind in ["rush", "flank", "snipe"]:
		Settings.opponents = 1
		Brain.rng.seed = 3
		await begin(main.Mode.COMPUTER)
		me = main.mechs[0]
		main.brains[0].tactic = Tuning.TACTICS.filter(func(t): return t.name == kind)[0]
		main.brains[0]._rethink = 999.0
		main.brains[0].skill = Tuning.SKILLS[0].duplicate()
		main.brains[0].skill.react = 999.0       # it never fires
		place(me, Vector3(0, 0, 20), Vector3(0, 3, -30))
		await secs(8.0)
		var away := 0.0
		var angle := 0.0
		for i in 600:
			await physics_frame
			var to: Vector3 = main.mechs[1].position - me.position
			away += to.length() / 600.0
			angle += rad_to_deg(Vector3.FORWARD.angle_to(Vector3(to.x, 0, to.z))) / 600.0
		kept[kind] = [away, angle]
	check(kept.rush[0] < 20.0 and kept.snipe[0] > 30.0, "a sniper keeps far away and a rusher comes close (%d and %d m)" % [kept.snipe[0], kept.rush[0]])
	check(kept.flank[1] > 60.0 and kept.flank[1] > kept.snipe[1], "a flanker goes round to the side or behind (%d degrees off where the player looks)" % kept.flank[1])
	# badly hurt, even an EASY one runs, hides, and comes back as a sniper
	var weak: Brain = main.brains[0]
	weak.brave = false
	weak.mech.take_hit(weak.mech.max_health * 0.7, me)
	took = 0.0
	while took < 10.0 and weak._at_spot < 0.5:
		await physics_frame
		took += 1.0 / 120.0
	check(weak.mode == Brain.Mode.RUN and weak.hidden_at(weak.mech.position), "badly hurt, it runs away and hides (%.1f s, %d m away)" % [took, weak.mech.position.distance_to(me.position)])
	await secs(Tuning.AI_RUN_TIME + 1.0)
	check(weak.mode == Brain.Mode.FIGHT and weak.tactic.name == "snipe", "then it comes back to fight from far away")
	Settings.opponents = 3
	main.start(main.Mode.COMPUTER)
	me = main.mechs[0]
	me.input.scripted = true
	await secs(Tuning.COUNTDOWN + 0.5)
	var mind: Brain = main.brains[0]
	var had: String = mind.tactic.name
	mind._rethink = 0.01
	await secs(0.1)
	check(mind.tactic.name != had and names.call().count(mind.tactic.name) == 1, "now and then one changes to a tactic the others aren't using (%s to %s)" % [had, mind.tactic.name])
	# three opponents: less health each, they take turns to shoot, and can't hurt each other
	Settings.opponents = 3
	Settings.skill = 0
	main.start(main.Mode.COMPUTER)
	me = main.mechs[0]
	me.input.scripted = true
	check(main.mechs.size() == 4 and main.mechs.slice(1).all(func(m): return m.max_health == Tuning.AI_HEALTH[2]), "three opponents have %d health each" % Tuning.AI_HEALTH[2])
	check(main.mechs[1].power == Tuning.AI_POWER[2] and me.power == 1.0, "and their shots are weaker than the player's")
	await secs(Tuning.COUNTDOWN + 0.2)
	for i in 3:
		place(main.mechs[i + 1], Vector3(-8.0 + i * 8.0, 0, 34), Vector3(0, 3, 0))
	place(me, Vector3(24, 0, 36), Vector3(0, 3, 34))
	var most := 0
	var fired := 0
	for i in 1200:
		await physics_frame
		var now: int = main.brains.filter(func(b): return b.mech.input.fire).size()
		most = maxi(most, now)
		fired += now
	check(most == 1 and fired > 20, "on EASY only one of them fires at a time")
	main.mechs[2].take_hit(8.0, main.mechs[1])
	check(main.mechs[2].health == main.mechs[2].max_health, "they can't hurt each other")
	main.mechs[1].take_hit(999.0, me)
	main.mechs[2].take_hit(999.0, me)
	await secs(0.2)
	check(main.state == main.State.FIGHT, "the round goes on while one opponent is standing")
	main.mechs[3].take_hit(999.0, me)
	await secs(0.2)
	check(main.wins == [1, 0] and main.message == "PLAYER 1 WINS THE ROUND", "knocking them all out wins the round")
	Settings.read()
	check(Settings.opponents == 1 and Settings.skill == 0, "tests don't change the remembered choices unless a button is pressed")
	Settings.opponents = Settings.opponents % 3 + 1
	Settings.skill = (Settings.skill + 1) % Tuning.SKILLS.size()
	Settings.write()
	Settings.read()
	check(Settings.opponents == 2 and Settings.skill == 1, "the number of opponents and their skill are remembered")

	# practice
	main.pads = []
	await begin(main.Mode.PRACTICE)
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
	Settings.volume = 3
	main.use_settings()
	check(AudioServer.is_bus_mute(0), "SOUND: OFF is silent")
	Settings.volume = 0
	main.use_settings()
	check(not AudioServer.is_bus_mute(0), "and it comes back on")
	main.show_menu()
	check(not paused and main.mechs.is_empty(), "back to the menu")
	await tanker()
	await hammer()
	await both_sides()
	DirAccess.remove_absolute(Settings.path)
	print("%d of %d checks passed" % [checks - fails, checks])
	quit(1 if fails else 0)
