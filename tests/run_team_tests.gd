extends SceneTree
## Checks team mode, two players against the computer. Apart from run_tests.gd so both can run at the same time:
##   godot --headless --path . --fixed-fps 60 --quit-after 60000 -s tests/run_team_tests.gd

var main: Node
var fails := 0
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	checks += 1
	fails += int(not ok)
	print(("ok    " if ok else "FAIL  ") + what)


func secs(t: float) -> void:
	for i in int(t * 120.0):
		await physics_frame


func begin(opponents := 2) -> void:
	Settings.opponents = opponents
	main.start(main.Mode.TEAM)
	for i in 2:
		main.mechs[i].input.scripted = true
	await secs(Tuning.COUNTDOWN + 0.2)


## The computer's mechs stand still, so a check is only about the players.
func calm() -> void:
	for b in main.brains:
		b.set_physics_process(false)
		b.mech.input.move = Vector2.ZERO
		b.mech.input.fire = false
		b.mech.input.fire2 = false


func place(m: Mech, at: Vector3, target: Vector3) -> void:
	m.reset(at, target)
	m.can_act = true


func _run() -> void:
	Settings.path = "user://test_team_%d.cfg" % OS.get_process_id()
	DirAccess.remove_absolute(Settings.path)
	root.size = Vector2i(1920, 1080)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	Brain.rng.seed = 3
	var two: Node = main._buttons.get_child(2)
	check(two.get_child(0).text == "2P VERSUS" and two.get_child(1).text == "2P TEAM", "the menu has both kinds of 2 player match, side by side")
	check(two.get_child(0).has_focus(), "the first one is highlighted")

	await begin(3)
	var a: Mech = main.mechs[0]
	var b: Mech = main.mechs[1]
	var foes: Array = main.mechs.slice(2)
	check(main.views.size() == 2 and main.views[0].mech == a and main.views[1].mech == b, "each player has their own half of the screen")
	check(foes.size() == 3 and a.foes == foes and b.foes == foes, "both fight the same three opponents")
	check(foes.all(func(f): return f.foes == [a, b] and f.max_health == Tuning.TEAM_AI_HEALTH[2]), "who fight both of them, tougher than against one player")
	check(main.sound.listeners == [a, b], "sounds are heard from both players' mechs")
	check(main.mechs.all(func(m): return main.arena.near(m.position, 1.0) == null), "nobody starts in cover")
	# the opponents share themselves out, and both get shots at them
	var on := {}
	for x in main.brains:
		on[x._foe] = on.get(x._foe, 0) + 1
	check(on.size() == 2, "three opponents go for both players, not one (%s)" % [on.values()])
	await secs(12.0)
	check(main.brains.filter(func(x): return x.my_turn).size() <= 2 or main.state != main.State.FIGHT, "on EASY two fire at a time, one for each player")

	# mates can't hurt each other
	await begin(1)
	a = main.mechs[0]
	b = main.mechs[1]
	var foe: Mech = main.mechs[2]
	calm()
	place(foe, Vector3(-30, 0, -30), Vector3(0, 3, 0))
	place(a, Vector3(30, 0, 30), Vector3(30, 3, 10))
	place(b, Vector3(30, 0, 14), Vector3(30, 3, -10))
	await secs(0.1)
	a.look_towards(b.chest())
	a.input.fire = true
	a.input.fire2 = true
	await secs(1.5)
	a.input.fire = false
	a.input.fire2 = false
	await secs(1.0)
	check(b.health == b.max_health and a.ammo < Tuning.MAGAZINE and a.rockets < Tuning.ROCKET_PACK, "shots and rockets don't hurt a teammate")
	check(not a.on_target, "and the crosshair doesn't turn red on them")

	# knocked out: down, not out
	b.take_hit(999.0, foe)
	check(not b.alive and main.state == main.State.FIGHT, "with one player down the round goes on")
	var stand := b.position
	await secs(1.0)
	check(b.reboot == 0.0, "from 16 metres away nothing happens")
	place(a, stand + Vector3(0, 0, 5), stand)
	await secs(Tuning.REBOOT_TIME * 0.5)
	var half := b.reboot
	check(half > 0.4 and half < 0.6 and not b.alive, "a teammate beside them starts the restart (%d%% after half the time)" % (half * 100))
	place(a, stand + Vector3(0, 0, 16), stand)
	await secs(0.5)
	check(b.reboot < half and b.reboot > 0.0, "walking away runs it back down, not to nothing at once")
	place(a, stand + Vector3(0, 0, 5), stand)
	await secs(Tuning.REBOOT_TIME)
	check(b.alive and is_equal_approx(b.health, b.max_health * Tuning.REBOOT_HEALTH) and main.sound.played.get("reboot", 0) == 1, "then they are up again, with part of their health")
	b.input.move = Vector2(0, 1)
	b.input.fire = true
	var shots := b.ammo
	await secs(0.6)
	check(b.position.distance_to(stand) > 1.5 and b.ammo < shots, "and can walk and shoot")
	b.input.move = Vector2.ZERO
	b.input.fire = false

	# time runs out: the health of both sides counts, a player who is down as none
	b.take_hit(999.0, foe)
	place(a, Vector3(30, 0, 34), Vector3(0, 3, 0))
	foe.health = foe.max_health * 0.6
	main.time_left = 0.01
	await secs(0.1)
	check(main.wins == [0, 1] and "THE COMPUTER WINS" in main.message, "time out: one player at full health and one down lose to an opponent with 60%")
	await secs(Tuning.ROUND_END_TIME + Tuning.COUNTDOWN + 0.4)
	calm()
	check(main.state == main.State.FIGHT and a.alive and b.alive and b.health == b.max_health, "the next round starts with both up and at full health")
	foe.take_hit(9999.0, a)
	check(main.wins == [1, 1] and main.message == "YOUR TEAM WINS THE ROUND", "knocking out every opponent wins the round")
	await secs(Tuning.ROUND_END_TIME + Tuning.COUNTDOWN + 0.4)
	calm()
	a.take_hit(999.0, foe)
	check(main.state == main.State.FIGHT, "one down")
	await secs(0.1)
	b.take_hit(999.0, foe)
	check(main.wins == [1, 2] and main.state == main.State.ROUND_END, "both down loses the round")
	await secs(1.0)
	check(not a.alive and a.reboot == 0.0 and not b.alive, "and nobody is restarted after the end")

	# an opponent changes to the other player when its own goes down
	await begin(1)
	a = main.mechs[0]
	b = main.mechs[1]
	var brain: Brain = main.brains[0]
	await secs(0.5)
	var first: Mech = brain._foe
	first.take_hit(999.0, main.mechs[2])
	await secs(0.1)
	check(brain._foe != first and brain._foe != null, "its player goes down: it goes for the other one")
	var hides: Array = main.arena.hide_spots.filter(func(s): return brain.hidden_at(s))
	first.alive = true
	first.health = first.max_health
	place(a, Vector3(0, 0, 32), Vector3.ZERO)
	place(b, Vector3(0, 0, -32), Vector3.ZERO)
	var both: Array = main.arena.hide_spots.filter(func(s): return brain.hidden_at(s))
	check(both.size() < hides.size(), "a hiding place must hide it from both players (%d of %d places left)" % [both.size(), hides.size()])

	# one player against the computer and two against each other are as they were
	main.start(main.Mode.COMPUTER)
	check(main.people == 1 and main.mechs[1].max_health == Tuning.AI_HEALTH[0] and main.mechs[0].mates.is_empty(), "1 player: no teammate, the usual opponent")
	main.start(main.Mode.VERSUS)
	check(main.mechs[0].team != main.mechs[1].team and main.mechs[0].mates.is_empty(), "versus: still against each other")
	main.mechs[1].can_act = true
	main.state = main.State.FIGHT
	main.mechs[1].take_hit(999.0, main.mechs[0])
	check(main.wins == [1, 0], "and a knock-out still ends the round")

	DirAccess.remove_absolute(Settings.path)
	print("%d of %d checks passed" % [checks - fails, checks])
	quit(1 if fails else 0)
