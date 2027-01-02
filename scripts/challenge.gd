class_name Challenge
extends Node
## Plays one challenge: fight through an arena to the boss. main.gd starts it, runs it every frame of the fight and draws
## what it says. The first one is ThreeDecks; what comes on each deck is in WAVES.
##
## A deck: its opponents drop in, a wave at a time. When all are beaten its gate opens, the players are patched up and a
## teammate who was down gets up again. Once everyone is through, the gate shuts behind them. If everyone is down they
## start again at the last gate with full health, as often as it takes.

enum Phase { FIGHT, GATE, LOST, WON }

const S := FoeModel.SCRAPPER
const GUN := FoeModel.GUNNER
const BIG := FoeModel.BRUISER
## Each deck's waves. They began as Mech Brawler's first level; more were added when that played as too short.
const WAVES := [
	[[S, S], [S, GUN, S], [S, S, GUN, GUN]],
	[[S, S, GUN], [BIG, S, GUN], [GUN, GUN, S, S], [BIG, BIG, S]],
	[[FoeModel.WRECKER, S, S]],
]
const BOSS_HELP := [GUN, GUN, S]   # who drops in when the boss gets angry
const TITLES := ["DECK 1", "DECK 2", "LANDING PAD"]
const LOOKS := {S: [Color("b07cff"), Color("4a3a5c")], GUN: [Color("c65cff"), Color("5b3f63")], BIG: [Color("8f7bff"), Color("6a5a9c")],
	FoeModel.WRECKER: [Color("ff6a4a"), Color("b02a24")]}       # the colour of its shots and bar, and its paint

var main: Node
var arena: ThreeDecks
var deck := 0
var wave := -1
var phase := Phase.FIGHT
var message := ""
var boss: Mech = null              # while it is fighting
var tries := 1
var _pool := {}                    # which opponent -> its mechs, made once and used again
var _coming: Array = []            # [which, seconds until it drops]
var _wait := 0.0
var _say_left := 0.0
var _lay := {}                     # a beaten opponent -> seconds it has been lying there
var _was_angry := false


func people() -> Array:
	return main.mechs.slice(0, main.people)


## Two players get one more Scrapper in every wave.
func _wave(d: int, w: int) -> Array:
	return WAVES[d][w] + ([S] if main.people > 1 else [])


## Every opponent it will need at the same time, made before the fight so nothing stutters later.
func make_foes() -> void:
	for d in WAVES.size():
		for w in WAVES[d].size():
			for which in LOOKS:
				var most := _wave(d, w).count(which) + (BOSS_HELP.count(which) if d == WAVES.size() - 1 else 0)
				while _pool.get_or_add(which, []).size() < most:
					_pool[which].append(_make(which))


func _make(which: String) -> Mech:
	var row: Dictionary = Tuning.FOES[which]
	var m: Mech = main._add_mech(which, 1, LOOKS[which][0], LOOKS[which][1], 0, FoeModel.ROWS[which].sides, which)
	m.max_health = row.health * (row.get("team", 1.0) if main.people > 1 else 1.0)
	m.power = row.power
	m.cam = {"offset": FoeModel.ROWS[which].eyes - Vector3(0, Tuning.CAM_PIVOT, 0), "fov": 56.0}
	m.foes = people()
	m.input.scripted = true
	var b := FoeBrain.new()
	b.mech = m
	b.arena = arena
	b.who = which
	b.row = row
	b.skill = row
	b.tactic = Tuning.FOE_POST
	b.slot = main.brains.size()
	b.squad = main.brains
	m.add_child(b)
	m.set_meta("brain", b)
	main.brains.append(b)
	_park(m)
	return m


## Out of the game until it is needed again.
func _park(m: Mech) -> void:
	m.alive = false
	m.visible = false
	m.process_mode = Node.PROCESS_MODE_DISABLED
	m.position = Vector3(0, -300, 0)
	_lay.erase(m)


## Start, or start again, at a deck.
func begin(at: int) -> void:
	deck = at
	wave = -1
	phase = Phase.FIGHT
	boss = null
	_coming.clear()
	for which in _pool:
		for m in _pool[which]:
			_park(m)
	for g in 2:
		arena.set_gate(g, false, true)
	arena.fight_on(deck)
	for i in main.people:
		var spot := arena.start_of(deck, i, main.people)
		main.mechs[i].reset(spot, spot + Vector3(30, 2.5, 0))
	_wait = 1.0
	_was_angry = false


func run(delta: float) -> void:
	_say_left -= delta
	if _say_left <= 0.0:
		message = ""
	for m in _lay.keys():
		_lay[m] += delta
		if _lay[m] > Tuning.FOE_LIES:
			_park(m)
	match phase:
		Phase.FIGHT:
			_drop(delta)
			if boss and boss.get_meta("brain").angry and not _was_angry:
				_was_angry = true
				_say("WRECKER-01 CALLS FOR HELP!", 2.0)
				for i in BOSS_HELP.size():
					_coming.append([BOSS_HELP[i], 0.5 + i * 0.45])
			if _coming.is_empty() and not _fighting().any(func(m): return true):
				_wait -= delta
				if _wait <= 0.0:
					_next_wave()
		Phase.GATE:
			_through()
		Phase.LOST:
			_wait -= delta
			if _wait <= 0.0:
				tries += 1
				main.shots.clear()
				arena.restore()
				begin(deck)
				for m in people():
					m.can_act = true
				_say("TRY AGAIN", 1.5)
		Phase.WON:
			_wait -= delta
			if _wait <= 0.0:
				main.challenge_won()


func _fighting() -> Array:
	return main.mechs.slice(main.people).filter(func(m): return m.alive)


## How many are still to beat on this deck.
func left() -> int:
	var n := _coming.size() + _fighting().size()
	for w in range(wave + 1, WAVES[deck].size()):
		n += _wave(deck, w).size()
	return n


func _next_wave() -> void:
	wave += 1
	if wave >= WAVES[deck].size():
		_cleared()
		return
	_wait = Tuning.FOE_WAVE_GAP
	var all := _wave(deck, wave)
	for i in all.size():
		_coming.append([all[i], 0.3 + i * 0.45])
	if all[0] == FoeModel.WRECKER:
		_say("WRECKER-01", 2.5)


func _drop(delta: float) -> void:
	for c in _coming.duplicate():
		c[1] -= delta
		if c[1] > 0.0:
			continue
		_coming.erase(c)
		var free: Array = _pool[c[0]].filter(func(m): return not m.alive)
		var m: Mech = free[0]
		for f in free:             # one that isn't still lying on the deck, if there is one
			if not f in _lay:
				m = f
		_lay.erase(m)
		m.process_mode = Node.PROCESS_MODE_INHERIT
		m.visible = true
		var at := ThreeDecks.PAD if c[0] == FoeModel.WRECKER else _landing()
		var to: Mech = people()[0]
		for p in people():
			if p.alive and p.global_position.distance_to(at) < to.global_position.distance_to(at):
				to = p
		m.reset(at + Vector3(0, Tuning.FOE_DROP, 0), to.chest())
		m.can_act = true
		m.get_meta("brain").reset()
		if c[0] == FoeModel.WRECKER:
			boss = m


## An open place on this deck, in front of the players and not on top of them or of each other.
func _landing() -> Vector3:
	var best := arena.start_of(deck, 0, 1) + Vector3(30, 0, 0)
	var least := INF
	for p: Vector3 in arena.posts:
		var score := Brain.rng.randf() * 12.0
		for who: Mech in people():
			if not who.alive:
				continue
			var to := p - who.global_position
			var far := to.length()
			score += maxf(16.0 - far, 0.0) * 20.0 + maxf(far - 34.0, 0.0)
			if to.dot(Basis(Vector3.UP, deg_to_rad(who.yaw)) * Vector3.FORWARD) < 0.3 * far:
				score += 15.0
		for m: Mech in _fighting():
			score += maxf(7.0 - Vector2(p.x - m.position.x, p.z - m.position.z).length(), 0.0) * 20.0
		if score < least:
			least = score
			best = p
	return best


## Someone was beaten: one of them, or one of the players.
func down(m: Mech) -> void:
	if m in people():
		if phase != Phase.WON and people().all(func(x): return not x.alive):
			phase = Phase.LOST
			_wait = Tuning.ROUND_END_TIME
			_say("SHUT DOWN. BACK TO THE GATE" if deck > 0 else "SHUT DOWN. BACK TO THE START", 99.0)
			main.sound.play("draw")
		return
	_lay[m] = 0.0
	main.blasts.burst(m.chest(), true) if m == boss else main.blasts.thump(m.chest(), Vector3.UP)
	if m == boss:
		main.sound.play_at("explosion", m.chest())
		boss = null
		phase = Phase.WON
		_wait = Tuning.ROUND_END_TIME
		_say("WRECKER-01 IS BEATEN!", 99.0)
		_coming.clear()
		for helper in _fighting():       # its helpers shut down with it
			helper.take_hit(helper.health, people()[0])
		main.sound.play("round_won")


func _cleared() -> void:
	phase = Phase.GATE
	arena.set_gate(deck, true)
	main.sound.play("round_won")
	main.sound.play_at("bash_metal", arena.gates[deck].position)
	_say("DECK CLEARED. GO THROUGH THE GATE", 3.0)
	for m: Mech in people():
		if not m.alive:
			m.restart_now()
		m.health = minf(m.health + m.max_health * Tuning.DECK_REPAIR, m.max_health)


## Where the players should go, for the marker on their screens; null while there is a fight.
func goal() -> Variant:
	return Vector3(ThreeDecks.ENDS[deck + 1] + 4.0, 4.0, 0) if phase == Phase.GATE else null


func _through() -> void:
	var past := people().filter(func(m): return m.global_position.x > ThreeDecks.ENDS[deck + 1] + 5.0)
	if past.size() < main.people:
		if past.size() > 0:
			for m in people():
				if not m in past:
					_say("WAITING FOR %s" % m.name, 0.3)
		return
	arena.set_gate(deck, false)
	deck += 1
	wave = -1
	phase = Phase.FIGHT
	_wait = 1.2
	arena.fight_on(deck)
	_say(TITLES[deck], 1.8)


func _say(what: String, for_secs: float) -> void:
	message = what
	_say_left = for_secs
