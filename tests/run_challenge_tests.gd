extends SceneTree
## Checks the first challenge, THREE DECKS:
##   godot --headless --path . --fixed-fps 60 --quit-after 60000 -s tests/run_challenge_tests.gd

var main: Node
var fails := 0
var checks := 0
var arena: ThreeDecks
var c: Challenge


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	checks += 1
	fails += int(not ok)
	print(("ok    " if ok else "FAIL  ") + what)


func secs(t: float) -> void:
	for i in int(t * 120.0):
		await physics_frame


## A challenge with the countdown over, at the start of a deck. The first wave is still to come.
func begin(people: int, deck := 0) -> void:
	Settings.challengers = people
	main.start(main.Mode.CHALLENGE)
	c = main.challenge
	arena = main.arena
	for i in people:
		main.mechs[i].input.scripted = true
	c.begin(deck)
	main._let_act(true)
	main.state = main.State.FIGHT
	main.wait = 0.0


func put(m: Mech, at: Vector3, target: Vector3) -> void:
	m.reset(at, target)
	m.can_act = true


## One opponent on its own, on the floor and awake, with no more to come.
func only(which: String, at: Vector3, target: Vector3) -> Mech:
	c._coming = [[which, 0.0]]
	c.wave = 0
	c._wait = 99.0
	await secs(0.1)
	var m: Mech = c._fighting()[0]
	put(m, at, target)
	m.get_meta("brain").landed = true
	return m


func beat_all() -> void:
	for m in c._fighting():
		m.take_hit(9999.0, main.mechs[0])


## How far anything is inside the cover, metres.
func inside(m: Mech) -> float:
	var deep := 0.0
	for f: Array in m.model.hull_print:
		var mid: Vector3 = m.global_position + Basis(Vector3.UP, deg_to_rad(m.yaw)) * Vector3(f[0].x, 0, f[0].y)
		deep = maxf(deep, arena.push_out(Vector2(mid.x, mid.z), f[1], deg_to_rad(m.yaw), m.global_position.y + f[2], 0.05).length())
	return deep


func _run() -> void:
	Settings.path = "user://test_challenge_%d.cfg" % OS.get_process_id()
	DirAccess.remove_absolute(Settings.path)
	root.size = Vector2i(1920, 1080)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	Brain.rng.seed = 4

	# the menu
	main.menu._go(Menu.Page.CHALLENGE)
	check(main.menu.choices.has("CHALLENGERS") and Settings.challengers == 2, "the challenge page asks how many play")
	main.menu.choices.CHALLENGERS.get_meta("step").call(1)
	Settings.challengers = 2
	Settings.read()
	check(Settings.challengers == 1, "and remembers it")
	main.menu.back()
	check(main.menu.page == Menu.Page.HOME, "B goes back to the home screen")

	# one player
	begin(1)
	var a: Mech = main.mechs[0]
	check(main.solo and main.views.size() == 1 and main.people == 1, "one player has the whole screen")
	check(not arena.gate_open(0) and not arena.gate_open(1), "both gates start shut")
	check(c._fighting().is_empty() and c.left() == 9, "nobody is there yet; nine to beat on deck 1")
	check(arena.near(a.position, 3.0) == null, "the player starts clear of the cover")
	for d in 3:
		arena.fight_on(d)
		check(arena.posts.size() > 20 and arena.posts.all(func(p): return p.x > ThreeDecks.ENDS[d] and p.x < ThreeDecks.ENDS[d + 1]), "deck %d: opponents keep to it (%d places)" % [d + 1, arena.posts.size()])
	arena.fight_on(0)
	await secs(1.9)
	check(c._fighting().size() == 2 and c._fighting().all(func(m): return m.position.y > 1.0 or m.is_on_floor()), "two Scrappers drop in")
	await secs(1.0)
	check(c._fighting().all(func(m): return m.is_on_floor() and m.get_meta("brain").landed and m.position.x < ThreeDecks.ENDS[1]), "and land on this deck")
	check(c._fighting().all(func(m): return m.tall() < 2.6), "about half as tall as a player")

	# a shut gate stops shots and mechs, an open one doesn't
	beat_all()
	c._wait = 99.0
	c.wave = 0
	put(a, Vector3(-50, 0, 0), Vector3(-34, 3, 0))
	check(a.ray(Vector3(-40, 3, 0), Vector3(-28, 3, 0)).get("collider") == arena.gates[0], "a shut gate stops shots")
	check(arena.path(Vector3(-45, 0, 0), Vector3(-20, 0, 4)).is_empty(), "there is no way past it")
	a.input.move = Vector2(0, 1)
	await secs(2.5)
	check(a.position.x < ThreeDecks.ENDS[1] - 0.6, "a mech can't walk through it")
	a.input.move = Vector2.ZERO
	arena.set_gate(0, true)
	await secs(ThreeDecks.GATE_TIME / 2.0)
	check(a.ray(Vector3(-40, 1, 0), Vector3(-28, 1, 0)).get("collider") == arena.gates[0] and a.ray(Vector3(-40, 7, 0), Vector3(-28, 7, 0)).is_empty(), "half open it stops what it looks like it stops")
	await secs(ThreeDecks.GATE_TIME / 2.0 + 0.1)
	check(arena.gate_open(0) and not arena.path(Vector3(-45, 0, 0), Vector3(-20, 0, 4)).is_empty(), "open, there is a way through")
	arena.set_gate(0, false)
	await secs(ThreeDecks.GATE_TIME + 0.1)
	check(arena.path(Vector3(-45, 0, 0), Vector3(-20, 0, 4)).is_empty() and a.ray(Vector3(-40, 1, 0), Vector3(-28, 1, 0)).get("collider") == arena.gates[0], "and shut again")

	# clearing a deck
	begin(1)
	a = main.mechs[0]
	a.health = 60.0
	for w in Challenge.WAVES[0].size():
		await secs(3.6)
		beat_all()
	await secs(1.7)
	check(c.phase == Challenge.Phase.GATE and arena._to[0] == 1.0 and c.goal() != null, "the last one is beaten: the gate opens and a marker shows the way")
	check(is_equal_approx(a.health, 60.0 + a.max_health * Tuning.DECK_REPAIR), "and the player is patched up")
	await secs(2.6)
	check(c._pool.values().all(func(l): return l.all(func(m): return not m.visible)), "beaten ones are cleared away")
	put(a, Vector3(-45, 0, 0), Vector3(-20, 3, 0))
	a.input.move = Vector2(0, 1)
	await secs(2.6)
	a.input.move = Vector2.ZERO
	check(c.deck == 1 and c.phase == Challenge.Phase.FIGHT and arena._to[0] == 0.0, "through the gate deck 2 begins, and the gate shuts behind")
	await secs(3.5)
	check(c._fighting().size() == 3 and c._fighting().all(func(m): return m.position.x > ThreeDecks.ENDS[1] and m.position.x < ThreeDecks.ENDS[2]), "its opponents drop on deck 2")

	# losing
	for crate in arena.crates():
		arena.hurt(crate[0], 999.0, Vector3.RIGHT)
	a.take_hit(9999.0, c._fighting()[0])
	check(c.phase == Challenge.Phase.LOST and main.state == main.State.FIGHT, "the player goes down")
	await secs(Tuning.ROUND_END_TIME + 0.2)
	check(a.alive and a.can_act and a.health == a.max_health and c.deck == 1 and c.wave == -1 and a.position.distance_to(arena.start_of(1, 0, 1)) < 1.0, "and starts again at that gate with full health")
	check(c._fighting().is_empty() and arena.crates().size() == arena._crates.size() and not arena.gate_open(0), "with that deck as it was")

	# a Scrapper: it runs up, glows, and claws; stepping aside beats it
	begin(1)
	a = main.mechs[0]
	put(a, Vector3(-70, 0, 0), Vector3(-50, 3, 0))
	var foe: Mech = await only(Challenge.S, Vector3(-58, 0, 0), a.chest())
	var fastest := 0.0
	var was := 0.0
	var glowed := 0.0
	for i in 720:
		await physics_frame
		var now: float = foe.model.warn
		fastest = maxf(fastest, absf(now - was) * 120.0)
		was = now
		if a.health == a.max_health:
			glowed = maxf(glowed, now)
	check(a.health < a.max_health and a.health > a.max_health * 0.6, "a Scrapper reaches a player who stands still and claws them (%d left)" % a.health)
	check(glowed > 0.9 and fastest < 3.1, "it glows first, and the glow comes and goes slowly, never a flash (%.1f a second)" % fastest)
	put(a, Vector3(-70, 0, 0), Vector3(-50, 3, 0))
	put(foe, Vector3(-58, 0, 0), a.chest())
	var dodges := 0
	for i in 1200:
		await physics_frame
		a.input.dodge = 0
		if foe.swings[1] > 0.38 and foe.swings[1] < 0.45 and not a.dodging:
			a.input.dodge = 1
			dodges += 1
		a.boost = 100.0
	a.input.dodge = 0
	check(dodges > 1 and a.health == a.max_health, "dodging when it glows beats every blow (%d)" % dodges)
	foe.take_hit(Tuning.SHOT_DAMAGE * 4.0, a)
	check(not foe.alive, "four blaster shots beat it")

	# what sticks out of a round body can be hit too
	begin(1)
	a = main.mechs[0]
	put(a, Vector3(-80, 0, 0), Vector3(-60, 3, 0))
	foe = await only(Challenge.GUN, Vector3(-58, 0, 4), a.chest())
	await secs(0.2)
	var muzzle: Vector3 = foe.model.mounts[1].global_transform * Vector3(0, 0, 1.7 / MechModel.SIZE)
	check(a.ray(muzzle + Vector3(0, 4, 0), muzzle - Vector3(0, 1, 0)).get("collider") == foe, "a shot at the Gunner's barrel hits the Gunner")
	var ammo: int = foe.ammo
	await secs(6.0)
	check(foe.ammo < ammo and ammo - foe.ammo <= 4 and foe.position.distance_to(a.position) > 12.0, "a Gunner keeps away and fires one bolt at a time (%d)" % (ammo - foe.ammo))

	# the boss
	begin(1, 2)
	a = main.mechs[0]
	await secs(3.2)
	var boss: Mech = c.boss
	check(boss != null and boss.is_on_floor() and boss.tall() > 1.6 * a.tall(), "WRECKER-01 lands on the pad, far bigger than a player")
	check(boss.model.heads[1] != null and boss.sides == [Mech.ROCKETS, Mech.BOOSTER], "with its booster hammer")
	check(c._fighting().size() == 3, "and two Scrappers beside it")
	for m in c._fighting():
		if m != boss:
			m.take_hit(9999.0, a)
	var brain: FoeBrain = boss.get_meta("brain")
	put(a, ThreeDecks.PAD + Vector3(-18, 0, 0), boss.chest())
	put(boss, ThreeDecks.PAD, a.chest())
	main.shots.clear()
	brain._doing = FoeBrain.Do.MOVE
	brain._foe = a
	brain._pause = 99.0
	brain._strike(Tuning.BOSS_RAM)
	await secs(Tuning.BOSS_RAM.windup * 0.8)
	var start := boss.position
	check(start.distance_to(ThreeDecks.PAD) < 0.5 and boss.model.warn > 0.9 and a.health == a.max_health, "it winds up for a ram, glowing, before it moves")
	await secs(1.6)
	check(a.health < a.max_health, "a player who stands still is rammed")
	put(a, ThreeDecks.PAD + Vector3(-18, 0, 0), boss.chest())
	put(boss, ThreeDecks.PAD, a.chest())
	brain._pause = 99.0
	brain._strike(Tuning.BOSS_RAM)
	await secs(Tuning.BOSS_RAM.windup * 0.85)
	a.input.dodge = 1
	await secs(0.02)
	a.input.dodge = 0
	await secs(1.6)
	check(a.health == a.max_health and boss.position.distance_to(ThreeDecks.PAD) > 7.0, "one dodge to the side and it goes straight past (%.0f m)" % boss.position.distance_to(ThreeDecks.PAD))
	boss.take_hit(boss.max_health * 0.51, a)
	await secs(0.1)
	check(brain.angry and "HELP" in c.message, "below half health it gets angry and calls for help")
	await secs(3.0)
	check(c._fighting().size() == 4, "two Gunners and a Scrapper drop in")
	put(boss, ThreeDecks.PAD, a.chest())
	boss.health = 100.0
	brain._pause = 99.0
	brain._strike(Tuning.melee(Mech.BOOSTER))
	await secs(Tuning.FOE_BLOWS[Mech.BOOSTER].windup * Tuning.BOSS_ANGER.windup + 0.1)
	var head: Node3D = boss.model.heads[1]
	var from := head.global_position
	await secs(0.03)
	check((head.global_position - from).normalized().dot(head.global_basis.z.normalized()) > 0.6, "its hammer goes face first, the motors pushing from behind")
	boss.take_hit(9999.0, a)
	check(c.phase == Challenge.Phase.WON and c._fighting().is_empty(), "beating it wins the challenge, and its helpers shut down")
	await secs(Tuning.ROUND_END_TIME + 0.2)
	check(main.state == main.State.MATCH_END and main.menu.page == Menu.Page.END, "and ends it")
	main.start(main.mode)
	check(main.challenge != null and main.challenge.deck == 0, "PLAY AGAIN starts it again")

	# two players
	begin(2)
	a = main.mechs[0]
	var b: Mech = main.mechs[1]
	check(main.views.size() == 2 and a.mates == [b] and b.mates == [a] and a.team == b.team and a.foes == b.foes, "two players fight on the same side")
	check(c.left() == 12, "with one more Scrapper in each wave")
	b.health = 0.0
	b.alive = false
	c.wave = Challenge.WAVES[0].size() - 1
	c._wait = 0.0
	await secs(0.1)
	check(b.alive and b.health > 0.0 and c.phase == Challenge.Phase.GATE, "clearing the deck gets a teammate who was down up again")
	await secs(ThreeDecks.GATE_TIME)
	put(a, Vector3(-24, 0, 0), Vector3(0, 3, 0))
	await secs(0.2)
	check(c.deck == 0 and "WAITING FOR PLAYER 2" in c.message, "the next deck waits for both players")
	put(b, Vector3(-26, 0, 6), Vector3(0, 3, 0))
	await secs(0.1)
	check(c.deck == 1, "and starts when both are through")
	a.take_hit(9999.0, null)
	check(c.phase == Challenge.Phase.FIGHT, "one player down isn't the end")

	# a real fight, with the players standing and shooting: nothing ends up inside the cover or off the deck
	begin(2, 1)
	var deepest := 0.0
	var worst := ""
	var lost := ""
	var closest := INF
	for i in 2:
		main.mechs[i].max_health = 99999.0
		main.mechs[i].health = 99999.0
	c.wave = 0
	c._wait = 0.0
	await secs(2.0)
	for i in 300:
		await secs(0.1)
		for m: Mech in c._fighting():
			if not m.is_on_floor():
				continue
			var deep := inside(m)
			if deep > deepest:
				deepest = deep
				worst = "%s at %s" % [m.foe, m.position.round()]
			if m.position.x < ThreeDecks.ENDS[1] or m.position.x > ThreeDecks.ENDS[2] or absf(m.position.z) > 36.0 or m.position.y < -0.2:
				lost = "%s at %s" % [m.foe, m.position]
	check(deepest < 0.35, "no opponent's body ends up in the cover in 30 s of fighting (%.2f m, %s)" % [deepest, worst])
	check(lost == "", "and none leaves its deck %s" % lost)
	check(main.mechs[0].health < 99999.0 or main.mechs[1].health < 99999.0, "they do fight")

	# and everything else is as it was
	main.start(main.Mode.VERSUS)
	check(main.challenge == null and main.arena.half == Arena.HALF and main.mechs.size() == 2, "a match after it has the usual arena")

	DirAccess.remove_absolute(Settings.path)
	print("%d of %d checks passed" % [checks - fails, checks])
	quit(1 if fails else 0)
