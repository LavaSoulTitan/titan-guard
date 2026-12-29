class_name Brain
extends Node
## Plays one mech for the computer in a 1 player match.
##
## It is held to what a player can do: it presses the same walk, jump and fire buttons, it
## turns no faster than a controller stick does, its gun heats up the same, and it gets no
## aim help. How good it is comes from one row of Tuning.SKILLS.
##
## What it does: walk round the cover until it can see the player, then side-step at the
## distance it likes while firing short bursts. When it is hurt or its gun is hot, the
## better ones go behind cover for a moment.
##
## Each one also has a tactic (a row of Tuning.TACTICS: rush in, hang back, go round the
## side...), dealt at random every round and changed now and then, and they keep apart
## from each other, so a group doesn't move as one swarm.

enum Mode { FIGHT, HIDE }

## All the computer's dice. Its own, so a test can give it a seed and get the same fight every time
## (the game's shared dice are also used by the sound, which depends on the real clock).
static var rng := RandomNumberGenerator.new()

var mech: Mech
var arena: Arena
var skill: Dictionary = Tuning.SKILLS[0]
var tactic: Dictionary = Tuning.TACTICS[0]
var squad: Array = []          # every computer mech's Brain, this one included
var slot := 0                  # 0, 1 or 2
var lane := 0                  # -1, 0 or 1: which side of the arena it comes round (see Arena.path)
var my_turn := true            # opponents take turns to shoot (see share_turns)
var waited := 0.0              # seconds since its last turn
var sees := false              # nothing between its gun and the player
var mode := Mode.FIGHT
var hide_at = null             # the spot it is hiding at, or null

var _foe: Mech
var _seen_for := 0.0
var _unseen_for := 0.0
var _path := PackedVector3Array()
var _path_age := 99.0
var _path_to := Vector3.ZERO
var _rethink := 0.0            # seconds until it changes tactic
var _side := 1.0               # which way it side-steps
var _side_left := 0.0
var _burst := 0.0              # seconds of firing left
var _rest := 0.0               # seconds of pause left
var _cooling := false
var _miss := Vector2.ZERO      # how far off its aim is at the moment, degrees
var _miss_to := Vector2.ZERO
var _miss_left := 0.0
var _off := 0.0                # degrees still to turn
var _stuck := 0.0
var _no_spread := 0.0          # after walking into something, it stops minding the others for a moment
var _hurt := 0.0               # damage taken since it last hid
var _hide_check := 0.0
var _hiding_for := 0.0
var _at_spot := 0.0


func _ready() -> void:
	mech.was_hit.connect(func(_m, _by, damage): _hurt += damage)


## A fresh round.
func reset() -> void:
	mode = Mode.FIGHT
	sees = false
	my_turn = true
	waited = 0.0
	hide_at = null
	_seen_for = 0.0
	_unseen_for = 0.0
	_path = PackedVector3Array()
	_path_age = 99.0
	_side = 1.0 if slot % 2 == 0 else -1.0
	_side_left = 1.0 + slot * 0.7
	_burst = 0.0
	_rest = 0.0
	_cooling = false
	_miss = Vector2.ZERO
	_stuck = 0.0
	_no_spread = 0.0
	_hurt = 0.0
	_rethink = rng.randf_range(Tuning.AI_RETHINK[0], Tuning.AI_RETHINK[1])


## Give every opponent a different tactic and a different way round the arena, at random.
static func deal(brains: Array) -> void:
	var pool := _shuffled(Tuning.TACTICS)
	var lanes := _shuffled([-1, 0, 1])
	for i in brains.size():
		brains[i].tactic = pool[i % pool.size()]
		brains[i].lane = lanes[i % lanes.size()]


static func _shuffled(from: Array) -> Array:
	var out := from.duplicate()
	for i in range(out.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var keep = out[i]
		out[i] = out[j]
		out[j] = keep
	return out


## Now and then it changes to a tactic none of the others is using.
func _think_again(delta: float) -> void:
	_rethink -= delta
	if _rethink > 0.0:
		return
	_rethink = rng.randf_range(Tuning.AI_RETHINK[0], Tuning.AI_RETHINK[1])
	var free := Tuning.TACTICS.filter(func(t): return not squad.any(func(b): return b.mech.alive and b.tactic == t))
	if not free.is_empty():
		tactic = free[rng.randi_range(0, free.size() - 1)]
		_path_age = 99.0


## Only `count` of the opponents fire at once. Those that can see the player go first, then
## whoever has waited longest. Call this every few seconds.
static func share_turns(brains: Array, count: int) -> void:
	var up := brains.filter(func(b): return b.mech.alive)
	up.sort_custom(func(a, b): return a.waited > b.waited if a.sees == b.sees else a.sees)
	for i in up.size():
		up[i].my_turn = i < count
		if up[i].my_turn:
			up[i].waited = 0.0


func _physics_process(delta: float) -> void:
	var inp := mech.input
	inp.move = Vector2.ZERO
	inp.fire = false
	inp.jump = false
	inp.used_mouse = true          # no aim help for the computer
	_foe = null
	for f: Mech in mech.foes:
		if f.alive and (_foe == null or _dist(f.global_position) < _dist(_foe.global_position)):
			_foe = f
	if not (mech.alive and mech.can_act) or _foe == null:
		return
	if not my_turn:
		waited += delta
	_think_again(delta)
	_look_for_foe(delta)
	_pick_mode(delta)
	var go := _where_to_walk(delta)
	_turn(delta)
	_walk(delta, go)
	_fire(delta)


func _look_for_foe(delta: float) -> void:
	var hit := mech.ray(mech.gun_pivot(), _foe.global_position + Mech.CHEST)
	sees = not hit.is_empty() and hit.collider == _foe
	if sees:
		_seen_for += delta
		_unseen_for = 0.0
	else:
		_seen_for = 0.0
		_unseen_for += delta


func _pick_mode(delta: float) -> void:
	if mech.heat >= skill.heat_stop or mech.overheat_left > 0.0:
		_cooling = true
	elif mech.heat < 30.0:
		_cooling = false
	if mode == Mode.FIGHT:
		if skill.hides and (_cooling or _hurt >= mech.max_health * Tuning.AI_HIDE_HURT):
			mode = Mode.HIDE
			hide_at = null
			_hide_check = 0.0
			_hiding_for = 0.0
			_at_spot = 0.0
			_hurt = 0.0
	else:
		_hiding_for += delta
		if (_at_spot >= Tuning.AI_HIDE_TIME and not _cooling) or _hiding_for > 8.0:
			mode = Mode.FIGHT
			hide_at = null
			_hurt = 0.0
			_path_age = 99.0


# ---------- walking ----------

## Which way to walk, as a direction on the floor (length 0 to 1).
func _where_to_walk(delta: float) -> Vector3:
	var here := mech.global_position
	if mode == Mode.HIDE:
		_hide_check -= delta
		if _hide_check <= 0.0:
			_hide_check = 1.0
			if hide_at == null or not hidden_at(hide_at):
				hide_at = _pick_hide()
				_path_age = 99.0
		if hide_at != null:
			if _dist(hide_at) < 1.0:
				_at_spot += delta
				return Vector3.ZERO
			return _follow(hide_at, delta)
	# going round the side: walk to its own place first
	var place = _flank_spot()
	if place != null and _dist(place) > 5.0:
		return _apart(_follow(place, delta))
	if not sees and _unseen_for > 0.4:
		return _apart(_follow(_foe.global_position, delta))
	# side-step round the player at the distance it likes
	var to := _flat(_foe.global_position - here)
	var far := to.length()
	var ahead := to / maxf(far, 0.01)
	var right := Vector3(-ahead.z, 0, ahead.x)
	_side_left -= delta
	_no_spread -= delta
	var crowd := _crowded_side(ahead, right)
	if crowd != 0.0 and _no_spread <= 0.0:
		_side = crowd
		_side_left = 0.5
	elif _side_left <= 0.0:
		_side = -_side
		_side_left = rng.randf_range(tactic.swap[0], tactic.swap[1])
	var push := clampf((far - tactic.range) / 6.0, -1.0, 1.0)
	return _apart(right * _side * tactic.step + ahead * push)


## If another opponent is in nearly the same direction from the player, which way to side-step
## (1 or -1) to open the angle between them; 0 if nobody is. This is what stops a group
## standing in one clump: they end up spread round the player.
func _crowded_side(ahead: Vector3, right: Vector3) -> float:
	var out := 0.0
	var closest := deg_to_rad(Tuning.AI_SPREAD)
	for b: Brain in squad:
		if b == self or not b.mech.alive:
			continue
		var other := _flat(b.mech.global_position - _foe.global_position).normalized()
		var angle := (-ahead).angle_to(other)
		if angle < closest:
			closest = angle
			if angle < 0.05:
				out = 1.0 if slot < b.slot else -1.0      # exactly in line: one goes each way
			else:
				out = -1.0 if right.dot(other) > 0.0 else 1.0
	return out


## Where a flanking opponent wants to stand: its tactic's distance from the player, a
## quarter turn round from where the other opponents are. Null for the other tactics.
## (An opponent on its own has nobody to turn from, so it circles the player.)
func _flank_spot():
	if tactic.flank == 0.0:
		return null
	var mid := _foe.global_position
	var others := Vector3.ZERO
	for b: Brain in squad:
		if b != self and b.mech.alive:
			others += _flat(b.mech.global_position - mid).normalized()
	var turn: float = tactic.flank
	if others.length() < 0.01:
		others = _flat(mech.global_position - mid)
		turn *= 0.45           # a gentle circle, staying at its distance
	var spot: Vector3 = mid + others.normalized().rotated(Vector3.UP, deg_to_rad(turn)) * tactic.range
	spot.x = clampf(spot.x, -Arena.HALF.x + 4.0, Arena.HALF.x - 4.0)
	spot.z = clampf(spot.z, -Arena.HALF.y + 4.0, Arena.HALF.y - 4.0)
	# the player is by a wall and that place is outside it: just fight from here
	if spot.distance_to(mid) < tactic.range * 0.6:
		return null
	return spot


## Steer away from opponents that are too close, so they spread out.
func _apart(go: Vector3) -> Vector3:
	for b: Brain in squad:
		if b == self or not b.mech.alive:
			continue
		var away := _flat(mech.global_position - b.mech.global_position)
		if away.length() < Tuning.AI_APART:
			go += away.normalized() * (1.0 - away.length() / Tuning.AI_APART) * 1.5
	return go.limit_length(1.0)


## The next step of the way to a spot, round the cover.
func _follow(to: Vector3, delta: float) -> Vector3:
	var here := mech.global_position
	_path_age += delta
	if _path_age > 0.6 or _path_to.distance_to(to) > 6.0:
		_path = arena.path(here, to, lane)
		_path_age = 0.0
		_path_to = to
	while _path.size() > 1 and _dist(_path[0]) < 1.6:
		_path.remove_at(0)
	var next: Vector3 = to if _path.is_empty() else _path[0]
	return _flat(next - here).limit_length(1.0)


func _walk(delta: float, go: Vector3) -> void:
	var local := Basis(Vector3.UP, deg_to_rad(mech.yaw)).inverse() * go
	mech.input.move = Vector2(local.x, -local.z) * skill.speed
	# walking into something: hop, and try the other way
	if go.length() > 0.5 and _flat(mech.velocity).length() < 1.5 and mech.is_on_floor():
		_stuck += delta
		if _stuck > 0.5:
			_stuck = 0.0
			mech.input.jump = true
			_side = -_side
			_side_left = 1.5
			_no_spread = 2.0
			_path_age = 99.0
	else:
		_stuck = 0.0


## True if cover would stop the player's shots at a spot.
func hidden_at(spot: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(_foe.gun_pivot(), spot + Mech.CHEST, Arena.WORLD_LAYER)
	return not mech.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## The nearest spot behind cover that isn't right next to the player.
func _pick_hide():
	var best = null
	var best_d := INF
	for spot: Vector3 in arena.hide_spots:
		var d := _dist(spot)
		if d < best_d and spot.distance_to(_foe.global_position) > 10.0 and hidden_at(spot):
			best = spot
			best_d = d
	return best


# ---------- aiming and firing ----------

func _turn(delta: float) -> void:
	var spot := _foe.global_position + Mech.CHEST
	if sees:
		# aim ahead of a moving mech, as far as its skill allows
		var flight := mech.gun_pivot().distance_to(spot) / Tuning.SHOT_SPEED
		spot += _flat(_foe.velocity) * flight * skill.lead
	_miss_left -= delta
	if _miss_left <= 0.0:
		_miss_left = rng.randf_range(0.4, 0.9)
		_miss_to = Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-0.5, 0.5)) * skill.miss
	_miss = _miss.lerp(_miss_to, minf(delta * 4.0, 1.0))
	var want := mech.angles_to(spot) + _miss
	var step: Vector2 = Tuning.TURN_SPEED * skill.turn * delta
	var turn := wrapf(want.x - mech.yaw, -180.0, 180.0)
	mech.yaw = wrapf(mech.yaw + clampf(turn, -step.x, step.x), -180.0, 180.0)
	mech.pitch = clampf(mech.pitch + clampf(want.y - mech.pitch, -step.y, step.y), Tuning.PITCH_DOWN, Tuning.PITCH_UP)
	_off = maxf(absf(wrapf(want.x - mech.yaw, -180.0, 180.0)), absf(want.y - mech.pitch))


func _fire(delta: float) -> void:
	var ready: bool = sees and my_turn and not _cooling and _seen_for >= skill.react and _off < 2.0
	_rest -= delta
	if ready and _burst <= 0.0 and _rest <= 0.0:
		_burst = skill.burst
	if _burst > 0.0:
		_burst -= delta
		if _burst <= 0.0:
			_rest = skill.rest
		mech.input.fire = ready and _clear_shot()


## Nothing but the player in front of the barrel: no cover, and no mech on its own side.
func _clear_shot() -> bool:
	if mech.blocked != null:
		return false
	var hit := mech.ray(mech.gun_pivot(), mech.aim_point)
	return hit.is_empty() or not (hit.collider is Mech and hit.collider.team == mech.team)


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)


func _dist(to: Vector3) -> float:
	return _flat(to - mech.global_position).length()
