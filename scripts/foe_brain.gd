class_name FoeBrain
extends Brain
## Plays one of a challenge's opponents. Simpler than Brain on purpose: each does one thing, so a player can learn it.
##   Scrapper and Bruiser run up and strike      Gunner keeps its distance, charges up and fires one bolt
##   WRECKER-01 strikes when close, and from further off rams across the deck or fires rockets
## Everything is shown before it happens: the mech glows (FoeModel.warn) for the whole windup, and an attack no longer
## turns with the player once it starts, so stepping or dodging aside always works.

enum Do { MOVE, ROCKETS }

var who := ""
var row: Dictionary                # of Tuning.FOES
var landed := false
var angry := false                 # the boss below half its health
var _pause := 0.0                  # until its next attack
var _charge := -1.0                # seconds into charging a bolt or a volley of rockets; -1 = not
var _doing := Do.MOVE
var _volley := 0.0


func reset() -> void:
	super()
	landed = false
	angry = false
	lane = 0
	_charge = -1.0
	_doing = Do.MOVE
	_volley = 0.0
	_pause = rng.randf_range(row.rest[0], row.rest[1])
	mech.pace = row.pace
	mech.model.blows[1] = null


func _physics_process(delta: float) -> void:
	var inp := mech.input
	inp.move = Vector2.ZERO
	inp.fire = false
	inp.fire2 = false
	inp.jump = false
	inp.reload = false
	inp.used_mouse = true
	if not landed:
		landed = mech.is_on_floor()
		return
	_pick_foe(delta)
	var warn := 0.0
	if mech.alive and mech.can_act and _foe != null:
		if not my_turn:
			waited += delta
		_pause -= delta
		_look_for_foe(delta)
		match who:
			FoeModel.GUNNER: warn = _shoot_from_afar(delta)
			FoeModel.WRECKER: warn = _be_the_boss(delta)
			_: warn = _run_up_and_strike(delta)
	# in and out slowly, so a glow never turns into a flash
	mech.model.warn = move_toward(mech.model.warn, warn, delta * (2.5 if warn > 0.0 else 1.5))


## Swinging now: it stands, and turns with the player only for the first part of the windup. Gives the warning glow.
func _swinging(delta: float) -> float:
	var m: Dictionary = mech.model.blow(1)
	var at: float = mech.swings[1]
	if at < m.windup * 0.6:
		_face(delta)
	_pause = rng.randf_range(row.rest[0], row.rest[1]) * (Tuning.BOSS_ANGER.rest if angry else 1.0)
	return 1.0 if at < m.windup + m.strike else 0.0


func _run_up_and_strike(delta: float) -> float:
	if mech.swings[1] >= 0.0:
		return _swinging(delta)
	_face(delta)
	var far := _dist(_foe.global_position)
	if far < row.near and my_turn and _pause <= 0.0 and sees and _off < 15.0:
		mech.input.fire = true
		return 1.0
	# while it rests or waits for its turn it circles, just out of reach
	_walk(delta, _circle(delta, Tuning.FOE_WAIT_AT) if (_pause > 0.0 or not my_turn) and far < Tuning.FOE_WAIT_AT + 4.0 and sees else _close_in(delta, far))
	return 0.0


func _shoot_from_afar(delta: float) -> float:
	_reload()
	if _charge < 0.0 or _charge < row.charge * 0.75:      # it holds still on its aim for the last part
		_turn(delta)
	if _charge >= 0.0:
		_charge += delta
		if _charge >= row.charge:
			mech.input.fire = _clear_shot()
			_charge = -1.0
			_pause = rng.randf_range(row.rest[0], row.rest[1])
		return 1.0
	if sees and my_turn and _pause <= 0.0 and _off < 3.0 and mech.ammo > 0:
		_charge = 0.0
		return 1.0
	_keep_post(delta)
	if post != null and _dist(post) > 3.5:
		_walk(delta, _apart(_follow(post, delta)))
	elif post != null:
		_walk(delta, _sway(delta))
	elif not sees:
		_walk(delta, _close_in(delta, 99.0))
	return 0.0


func _be_the_boss(delta: float) -> float:
	if not angry and mech.health < mech.max_health * 0.5:
		angry = true
		mech.pace = row.pace * Tuning.BOSS_ANGER.pace
		mech.made_sound.emit("knock_out", mech.global_position, 0.8)
	mech.input.reload = mech.rockets <= 0
	if mech.swings[1] >= 0.0:
		return _swinging(delta)
	_face(delta)
	if _doing == Do.ROCKETS:
		_charge += delta
		if _charge < row.charge:
			return 1.0
		_turn(delta)
		mech.input.fire2 = sees and mech.rockets > 0 and _charge < row.charge + row.volley
		if _charge > row.charge + row.volley or mech.rockets <= 0:
			_doing = Do.MOVE
			_pause = rng.randf_range(row.rest[0], row.rest[1]) * (Tuning.BOSS_ANGER.rest if angry else 1.0)
		return 0.5
	var far := _dist(_foe.global_position)
	if _pause <= 0.0 and sees and _off < 8.0:
		if far < row.near:
			_strike(Tuning.melee(Mech.BOOSTER))
			return 1.0
		elif far < row.ram and rng.randf() < 0.55:
			_strike(Tuning.BOSS_RAM)
			return 1.0
		elif mech.rockets > 0 and mech.rocket_reload <= 0.0:
			_doing = Do.ROCKETS
			_charge = 0.0
			return 1.0
	_walk(delta, _close_in(delta, far) if far > row.near * 0.7 else Vector3.ZERO)
	mech.input.jump = false
	return 0.0


func _strike(m: Dictionary) -> void:
	var mine := m.duplicate()
	if angry:
		mine.windup *= Tuning.BOSS_ANGER.windup
	mech.model.blows[1] = mine
	mech.input.fire = true


## Straight at the player when it can see them and is near, else round the cover.
func _close_in(delta: float, far: float) -> Vector3:
	if sees and far < 12.0:
		return _apart(_flat(_foe.global_position - mech.global_position).normalized())
	return _apart(_follow(_foe.global_position, delta))


func _circle(delta: float, at: float) -> Vector3:
	var to := _flat(_foe.global_position - mech.global_position)
	var ahead := to.normalized()
	_side_left -= delta
	if _side_left <= 0.0:
		_side = -_side
		_side_left = rng.randf_range(1.0, 2.5)
	return _apart(Vector3(-ahead.z, 0, ahead.x) * _side * 0.7 + ahead * clampf((to.length() - at) / 4.0, -1.0, 1.0))


## Turn to the player. Blows go the way the body faces, so there is nothing to aim.
func _face(delta: float) -> void:
	var to := _foe.global_position - mech.global_position
	var turn := wrapf(rad_to_deg(atan2(-to.x, -to.z)) - mech.yaw, -180.0, 180.0)
	var step: float = Tuning.TURN_SPEED.x * skill.turn * delta
	mech.yaw = wrapf(mech.yaw + clampf(turn, -step, step), -180.0, 180.0)
	_off = absf(turn)


func sees_from(spot: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(spot + Vector3(0, mech.row().eyes.y, 0), _foe.chest(), Arena.WORLD_LAYER)
	return mech.get_world_3d().direct_space_state.intersect_ray(q).is_empty()
