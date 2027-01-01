class_name Mech
extends CharacterBody3D
## One mech, about 5 m tall: how it walks, jumps, aims, shoots and gets hurt. Forward is -Z.
## What it looks like is in mech_model.gd (and tanker_model.gd for Tanker, which drives on tracks).
## The hull turns to where the player looks and the legs turn to where they walk.
## Each side carries one part (a blaster, a rocket pod, a hammer or a fist), and each trigger works its own side.
## Shots leave from the barrel and rockets from the pod.

signal was_hit(mech: Mech, by: Mech, damage: float)
signal stomped(at: Vector3, strength: float)     # took off or landed
signal made_sound(what: String, at: Vector3, strength: float)
signal knocked_out(mech: Mech, by: Mech)
signal rebooted(mech: Mech)                       # its teammate got it going again

const CHEST := Vector3(0, 3.1, 0)                # standing; chest() is where it is right now
const TALL := 5.0                                # the shape that shots hit
const GUN_PIVOT := Tuning.GUN_PIVOT              # on the right shoulder
const BARREL := 1.9                              # from the pivot to the end of the barrel
## The mechs a player can pick; `kind` is a row. Their rules are the same (speed, jump, health, blaster) so a match is fair.
##   radius: half the width of the shape that shots hit and that cover stops      chest: the height others aim at
##   paint: its own, and the one player 2 gets when both players pick the same mech
## What each looks like is in MechModel (Rustback) and TankerModel.
const KINDS := [
	{"name": "RUSTBACK", "radius": 1.3, "chest": 3.1, "paint": [Color("66753a"), Color("2f62a8")]},
	{"name": "TANKER", "radius": 1.7, "chest": 3.5, "paint": [Color("b8541d"), Color("2a7f86")]},
]
const TANKER := 1
## What a side of a mech can carry; `sides` holds a row for the left and one for the right.
const PARTS := ["ROCKETS", "HAMMER", "FIST", "BLASTER"]
const ROCKETS := 0
const HAMMER := 1
const FIST := 2
const BLASTER := 3
const LEFTS := PARTS
## What only a challenge's opponents carry, so the garage doesn't offer it (see FoeModel).
const NOTHING := 9
const CLAW := 10
const SLAM := 11
const BOOSTER := 12
const WORDS := ["ROCKET", "HAMMER", "PUNCH", "FIRE"]     # what the touch button for each says
const LEGS_TOP := 3.5              # legs and tracks are no taller than this, for another mech's parts above them
const FAR_REACH := 3.6             # no part of any mech is further than this from its middle
const RELOAD_TIP := 0.7                          # radians

var pid := 0
var foe := ""                      # one of a challenge's opponents (a row of FoeModel.ROWS) instead of one of KINDS
var pace := 1.0                    # how fast it walks, as a part of a player's speed
var kind := 0                      # a row of KINDS; set it before the mech goes into the game
var sides := [ROCKETS, BLASTER]    # what the left and the right side carry; set it before the mech goes into the game
var team := 0                      # shots from the same team do nothing
var colour := Color.WHITE          # its shots and its health bar
var paint := Color.WHITE           # its body
var input := PlayerInput.new()
var foes: Array = []               # the mechs this one fights
var mates: Array = []              # the other players on its side (team mode)
var shots: Shots                   # who draws and moves the bullets
var cam: Dictionary = Tuning.CAM_SPLIT

var max_health := Tuning.HEALTH
var health := Tuning.HEALTH
var alive := true
var reboot := 0.0                  # shut down: how much of the restart its teammate has done (0 to 1)
var can_act := false               # false during the countdown
var yaw := 0.0                     # degrees
var pitch := Tuning.PITCH_START

# For each side, left then right:
var loads := [Tuning.ROCKET_PACK, Tuning.MAGAZINE]   # shots or rockets left before it must reload
var reloads := [0.0, 0.0]          # seconds until its reload is done; 0 = not reloading
var swings := [-1.0, -1.0]         # seconds into a swing of its hammer or fist; -1 = not swinging
var _swing_way := Vector3.FORWARD  # the way the last swing goes: straight ahead of the mech as it began to fall
var _lunges := [false, false]
var _strucks := [false, false]
var _gaps := [0.0, 0.0]            # seconds until it can fire again
var _clicks := [false, false]      # empty, it has clicked since the trigger was pulled
var _tips := [0.0, 0.0]            # how far it is tipped up for a reload (0 to 1)
# The first side that carries each kind of part, for code that only cares about one (the computer's mechs, the display, the tests).
var left: int:
	get: return sides[0]
	set(v): sides[0] = v
var right: int:
	get: return sides[1]
	set(v): sides[1] = v
var ammo: int:
	get: return loads[sides.find(BLASTER)] if sides.has(BLASTER) else 0
	set(v):
		if sides.has(BLASTER): loads[sides.find(BLASTER)] = v
var reload_left: float:
	get: return reloads[sides.find(BLASTER)] if sides.has(BLASTER) else 0.0
	set(v):
		if sides.has(BLASTER): reloads[sides.find(BLASTER)] = v
var rockets: int:
	get: return loads[sides.find(ROCKETS)] if sides.has(ROCKETS) else 0
	set(v):
		if sides.has(ROCKETS): loads[sides.find(ROCKETS)] = v
var rocket_reload: float:
	get: return reloads[sides.find(ROCKETS)] if sides.has(ROCKETS) else 0.0
	set(v):
		if sides.has(ROCKETS): reloads[sides.find(ROCKETS)] = v
var swing: float:
	get: return swings[_melee_side()]
	set(v): swings[_melee_side()] = v
var kick := 0.0                    # a blast just thumped it: its player's camera dips (1 = right beside it), fading out
var boost := 100.0                 # energy for sprinting and dodging
var tired := false                 # it ran empty: no sprinting until it has filled a bit
var sprinting := false
var ducking := false               # crouched
var dodging := false               # in the air on a dodge
var power := 1.0                   # how hard its shots hit, as a part of the usual damage
var _boost_wait := 0.0
var _dodge_wait := 0.0
var _brake := 0.0                  # seconds of hard braking left after a dodge
var _shape := CapsuleShape3D.new()
var _shape_at := CollisionShape3D.new()
var _parts: Array[StaticBody3D] = []   # more of it that shots hit, outside that shape (see MechModel.solids)
var _mine: Array[RID] = []             # everything of its own, which its own shots pass
var _run := 0.0                    # 0 walking, 1 sprinting: how the legs move
var _slide := 0.0                  # seconds its feet still grip less after a shove

var aim_point := Vector3.ZERO      # where the shots are going
var on_target := false             # the crosshair is on another mech
var _help_to: Mech = null          # the mech the aim assist helps with, or null
var _near := 0.0                   # 1 with the crosshair on it, 0 at the edge of the assist's reach
var blocked = null                 # a spot where cover stops the shot early, or null
var hit_flash := 0.0               # this mech was just hit
var hit_from := Vector3.ZERO       # where the mech that hit it was standing
var hit_mark := 0.0                # this mech's shot just hit

var _wind_up := 0.0                # legs bending before a jump
var _landed := 0.0                 # how hard the last landing was (0 to 1), fading out
var _crouch := 0.0                 # how much shorter the legs are (0 to 1)
var _ducked := 0.0                 # 0 standing, 1 crouched
var _cam_y := 0.0                  # the height the camera follows

var model: MechModel
var arena: Arena                   # where the cover is, to keep its parts out of it; none in a bare test
var _against := Vector3.ZERO       # the way out of what it is touching this tick (nothing: zero), and where
var _against_at := Vector3.ZERO
var _against_what := ""
var _outline_was: Array = []       # its boxes for other mechs at the end of the last tick
var _patience := 0                 # ticks it has waited for a mech that moved into it to move out again
var _my_doing := false             # it moved into another mech and is not out of it yet
var _knock_wait := 0.0             # seconds since it last touched cover until a knock can be heard again
var _slid := 0.0                   # metres scraped along cover since the last scrape was heard
var _legs := 0.0                   # which way the legs face, radians
var _stride := 0.0
var _fall := 0.0
var _floor_y := 0.0                # the height of the floor it last stood on


## Its row of KINDS, or of FoeModel.ROWS.
func row() -> Dictionary:
	return KINDS[kind] if foe == "" else FoeModel.ROWS[foe]


## Half the width of the shape that shots hit, and how tall that is standing up.
func wide() -> float:
	return row().radius


func tall() -> float:
	return row().get("tall", TALL)


func far() -> float:
	return row().get("far", FAR_REACH)


static func strikes(part: int) -> bool:
	return part in [HAMMER, FIST, CLAW, SLAM, BOOSTER]


func _ready() -> void:
	add_to_group(&"mechs")
	collision_layer = Arena.MECH_LAYER
	collision_mask = Arena.WORLD_LAYER | Arena.MECH_LAYER | Arena.FENCE_LAYER
	_shape.radius = wide()
	_shape.height = tall()
	_shape_at.shape = _shape
	_shape_at.position.y = tall() / 2.0
	add_child(_shape_at)
	if foe != "":
		model = FoeModel.new()
		model.who = foe
	else:
		model = TankerModel.new() if kind == TANKER else MechModel.new()
	model.sides = sides.duplicate()
	model.setup(paint)
	add_child(model)
	_mine = [get_rid()]
	for points: PackedVector3Array in model.solids():
		var shape := ConvexPolygonShape3D.new()
		shape.points = points
		var at := CollisionShape3D.new()
		at.shape = shape
		var part := StaticBody3D.new()
		part.collision_layer = Arena.HIT_LAYER
		part.collision_mask = 0
		part.top_level = true          # it is put in its place by _pose, turned the way the model is
		part.set_meta("mech", self)
		part.add_child(at)
		add_child(part)
		_parts.append(part)
		_mine.append(part.get_rid())


## Back to full health at a start spot, with the crosshair on `look_at_point`.
func reset(at: Vector3, look_at_point: Vector3) -> void:
	position = at
	velocity = Vector3.ZERO
	health = max_health
	alive = true
	reboot = 0.0
	for i in 2:
		loads[i] = full(i)
		reloads[i] = 0.0
		swings[i] = -1.0
		_gaps[i] = 0.0
		_clicks[i] = false
		_tips[i] = 0.0
	_slide = 0.0
	kick = 0.0
	boost = 100.0
	tired = false
	sprinting = false
	ducking = false
	_shape.height = tall()
	_shape_at.position.y = tall() / 2.0
	dodging = false
	_boost_wait = 0.0
	_dodge_wait = 0.0
	_brake = 0.0
	_run = 0.0
	hit_flash = 0.0
	hit_mark = 0.0
	_fall = 0.0
	_wind_up = 0.0
	_landed = 0.0
	_crouch = 0.0
	_ducked = 0.0
	_against = Vector3.ZERO
	_slid = 0.0
	_knock_wait = 0.0
	_outline_was = []
	_my_doing = false
	_patience = 0
	model.reset()
	_cam_y = at.y
	look_towards(look_at_point)
	_legs = deg_to_rad(yaw)


## Put the crosshair on a spot. The camera is off to one side, so this takes a few goes.
func look_towards(spot: Vector3) -> void:
	var a := angles_to(spot)
	yaw = a.x
	pitch = a.y


## The yaw and pitch (x and y, degrees) that would put the crosshair on a spot.
func angles_to(spot: Vector3) -> Vector2:
	var keep := Vector2(yaw, pitch)
	var d := spot - global_position
	yaw = rad_to_deg(atan2(-d.x, -d.z))
	pitch = Tuning.PITCH_START
	for i in 20:
		var c := camera_transform()
		var want := c.basis.inverse() * (spot - c.origin)
		yaw = wrapf(yaw - rad_to_deg(atan2(want.x, -want.z)), -180.0, 180.0)
		pitch = clampf(pitch + rad_to_deg(atan2(want.y, -want.z)), Tuning.PITCH_DOWN, Tuning.PITCH_UP)
	var out := Vector2(yaw, pitch)
	yaw = keep.x
	pitch = keep.y
	return out


## Where this mech's player looks from. Worked out here, not read from the camera, so
## the crosshair and the shots always agree.
func camera_transform() -> Transform3D:
	var b := Basis.from_euler(Vector3(deg_to_rad(pitch), deg_to_rad(yaw), 0))
	var dip := Tuning.CAM_DIP * _landed * _landed + Tuning.DUCK_CAM * smoothstep(0.0, 1.0, _low())
	var at: Vector3 = Vector3(global_position.x, _cam_y + Tuning.CAM_PIVOT - dip, global_position.z) + b * cam.offset
	at.y = maxf(at.y, 0.6)
	return Transform3D(b, at)


func _process(delta: float) -> void:
	if alive:
		var turn := input.look(delta, lerpf(1.0, input.assist().slow, _near))
		turn += _pull(turn, delta)
		yaw = wrapf(yaw - turn.x, -180.0, 180.0)
		pitch = clampf(pitch + turn.y, Tuning.PITCH_DOWN, Tuning.PITCH_UP)
	else:
		input.mouse = Vector2.ZERO
	hit_flash = maxf(hit_flash - delta, 0.0)
	hit_mark = maxf(hit_mark - delta, 0.0)
	kick = maxf(kick - delta / Tuning.CAM_KICK_TIME, 0.0)
	_pose(delta)


func _physics_process(delta: float) -> void:
	input.poll()
	_restart(delta)
	var free := alive and can_act
	var want := Vector3.ZERO
	_use_boost(delta, free)
	_duck(free)
	if free:
		want = Basis(Vector3.UP, deg_to_rad(yaw)) * Vector3(input.move.x, 0, -input.move.y) * _top_speed() * lerpf(1.0, Tuning.LAND_SLOW, _landed)
	var grip := Tuning.ACCEL * delta * (1.0 if is_on_floor() else Tuning.AIR_CONTROL)
	if dodging:
		grip = 0.0                 # a dodge can't be steered
	elif _brake > 0.0 and is_on_floor():
		grip = Tuning.DODGE_STOP * delta
	elif _slide > 0.0:
		grip *= Tuning.SHOVE_GRIP      # just shoved by a blast: it slides
	_slide -= delta
	var flat := Vector3(velocity.x, 0, velocity.z).move_toward(want, grip)
	var pull := Tuning.GRAVITY_UP if velocity.y > 0.0 else Tuning.GRAVITY_DOWN
	velocity = Vector3(flat.x, velocity.y - pull * delta, flat.z)
	_dodge(free)
	_jump(delta, free)
	var was_up := not is_on_floor()
	var drop := -velocity.y
	var going := Vector3(velocity.x, 0, velocity.z)
	move_and_slide()
	for i in get_slide_collision_count():
		var met := get_slide_collision(i)
		var body := met.get_collider() as CollisionObject3D
		if body and (body is Mech or body.collision_layer & Arena.WORLD_LAYER) and absf(met.get_normal().y) < 0.5:
			var out := Vector3(met.get_normal().x, 0, met.get_normal().z).normalized()
			_touch(out, ((body as Mech).velocity - going).dot(out) if body is Mech else -going.dot(out), met.get_position(), "plate" if body is Mech else "")
	if dodging and is_on_floor() and velocity.y <= 0.0:
		dodging = false
		_brake = 0.15
		_dodge_wait = Tuning.DODGE_GAP
	if was_up and is_on_floor() and drop > 5.0:
		_landed = clampf(drop / Tuning.LAND_HARD, 0.0, 1.0)
		input.rumble(0.4 * _landed, _landed, 0.18)
		stomped.emit(global_position, _landed)
		made_sound.emit("land", global_position, _landed)
	_landed = maxf(_landed - delta / Tuning.LAND_TIME, 0.0)
	_clear_body(delta)
	_scrape(delta)
	_cam_y = lerpf(_cam_y, global_position.y, 1.0 - exp(-delta / Tuning.CAM_LAG))
	_aim()
	_reload(delta, free)
	for i in 2:
		match sides[i]:
			BLASTER: _shoot(i, delta, free)
			ROCKETS: _launch(i, delta, free)
			_: _hammer(i, delta, free)


## Sprinting and dodging share one store of energy, which fills again after a short rest.
func _use_boost(delta: float, free: bool) -> void:
	_dodge_wait -= delta
	_brake -= delta
	_boost_wait -= delta
	sprinting = free and input.sprint and not tired and not dodging and is_on_floor() and input.move.length() > 0.3
	if sprinting:
		boost = maxf(boost - Tuning.SPRINT_COST * delta, 0.0)
		_boost_wait = Tuning.BOOST_DELAY
		tired = boost <= 0.0
		if tired:
			input.sprint_off()
	elif _boost_wait <= 0.0:
		boost = minf(boost + Tuning.BOOST_FILL * delta, 100.0)
		if boost >= Tuning.BOOST_TIRED:
			tired = false


## Crouch or stand up. Anything that needs straight legs stands it up as well.
func _duck(free: bool) -> void:
	if free and input.duck and is_on_floor() and not dodging:
		ducking = not ducking
	if not free or input.jump or sprinting or dodging:
		ducking = false
	# what can be hit gets shorter with the mech (only while it is ducking: a landing doesn't count)
	_shape.height = tall() - Tuning.DUCK * _low()
	_shape_at.position.y = _shape.height / 2.0


## How far down it has crouched, 0 to 1.
func _low() -> float:
	return clampf(_ducked, 0.0, 1.0)


func _top_speed() -> float:
	if sprinting:
		return Tuning.SPRINT_SPEED
	return lerpf(Tuning.WALK_SPEED, Tuning.DUCK_SPEED, _low()) * pace


## The middle of its body, where others aim.
func chest() -> Vector3:
	return global_position + chest_up() - Vector3(0, Tuning.DUCK * _low(), 0)


## From its feet to the middle of its body when it stands.
func chest_up() -> Vector3:
	return Vector3(0, row().chest, 0)


## A low, fast hop straight to the left or right, whichever way the stick points.
func _dodge(free: bool) -> void:
	if not (free and input.dodge != 0 and is_on_floor()) or dodging or _wind_up > 0.0 or _dodge_wait > 0.0 or boost < Tuning.DODGE_COST:
		return
	velocity = Basis(Vector3.UP, deg_to_rad(yaw)) * Vector3(input.dodge, 0, 0) * Tuning.DODGE_SPEED + Vector3(0, Tuning.DODGE_HOP, 0)
	dodging = true
	boost -= Tuning.DODGE_COST
	_boost_wait = Tuning.BOOST_DELAY
	input.rumble(0.4, 0.5, 0.1)
	stomped.emit(global_position, 0.4)
	made_sound.emit("dodge", global_position, 1.0)


## The legs bend for a moment, then push off all at once.
func _jump(delta: float, free: bool) -> void:
	if free and input.jump and is_on_floor() and _wind_up <= 0.0:
		_wind_up = Tuning.JUMP_CROUCH
	elif _wind_up > 0.0:
		_wind_up -= delta
		if _wind_up <= 0.0 and free and is_on_floor():
			velocity.y = Tuning.JUMP_SPEED
			input.rumble(0.5, 0.4, 0.1)
			stomped.emit(global_position, 0.5)
			made_sound.emit("jump", global_position, 1.0)
	var bend := 0.32 * _landed
	if _wind_up > 0.0:
		bend = 0.28
	elif not is_on_floor():
		bend = 0.1 if velocity.y < 0.0 else -0.04      # legs at full stretch on the way up
	# down fast, up a bit slower
	_ducked = move_toward(_ducked, 1.0 if ducking else 0.0, delta * 5.0)
	_crouch = move_toward(_crouch, bend, delta * (6.0 if bend > _crouch else 3.5))


# ---------- aiming and shooting ----------

## How much a side holds when it is full: shots, rockets, or nothing for a hammer or a fist.
func full(i: int) -> int:
	return Tuning.MAGAZINE if sides[i] == BLASTER else (Tuning.ROCKET_PACK if sides[i] == ROCKETS else 0)


## A side's trigger: the left one for the left side.
func pulled(i: int) -> bool:
	return input.fire2 if i == 0 else input.fire


## The side whose hammer or fist the tests and the display mean: the first hammer, or else the first fist.
func _melee_side() -> int:
	return sides.find(HAMMER) if sides.has(HAMMER) else maxi(sides.find(FIST), 0)


## Where a side's blaster or pod turns, and where its shots leave it.
func pivot(i: int) -> Vector3:
	return global_position + Basis(Vector3.UP, deg_to_rad(yaw)) * model.spots[i]


func muzzle_of(i: int) -> Vector3:
	return pivot(i) + (aim_point - pivot(i)).normalized() * model.reach[i]


## The blaster's, or the pod's on a mech with no blaster, or about where the eyes are on one with neither.
func gun_pivot() -> Vector3:
	var i := sides.find(BLASTER) if sides.has(BLASTER) else sides.find(ROCKETS)
	return pivot(i) if i >= 0 else global_position + Basis(Vector3.UP, deg_to_rad(yaw)) * (model.gun_place * Vector3(0, 1, 1))


func muzzle() -> Vector3:
	return gun_pivot() + (aim_point - gun_pivot()).normalized() * model.barrel


func pod_pivot() -> Vector3:
	return pivot(maxi(sides.find(ROCKETS), 0))


func pod_muzzle() -> Vector3:
	return muzzle_of(maxi(sides.find(ROCKETS), 0))


# ---------- cover moves what sticks out of the round body ----------
# The mech walks as one upright column (_shape), but its shoulders, arms, gun, striding legs and tracks reach past
# it. So cover shoves those parts, and the mech with them, and so does another mech. Nothing that is drawn is
# inside cover or inside another mech.

## How far its legs are inside cover when turned this way, as the push (x, z) that gets them out, and whether
## cover pushes from two sides at once (no room).
func _feet_push(legs: float, duck: float) -> Array:
	return _push_of(model.footprints(duck), legs, Arena.STEP_UP)


## The same for its hull, arms, gun and all.
func _hull_push() -> Array:
	return _push_of(model.hull_print, deg_to_rad(yaw), 0.05)


## Cover that is lower than a piece's underside doesn't count for it (legs: or that they could step up on).
func _push_of(prints: Array, facing: float, step: float) -> Array:
	var push := Vector2.ZERO
	var squeezed := false
	var among: Variant = arena.near(global_position, far()) if arena else null
	if among != null:
		var turn := Basis(Vector3.UP, facing)
		for f: Array in prints:
			var mid := global_position + turn * Vector3(f[0].x, 0, f[0].y)
			var p := arena.push_out(Vector2(mid.x, mid.z), f[1], facing, global_position.y + f[2], step, among)
			squeezed = squeezed or p.dot(push) < -0.0004
			push = Vector2(Arena.wider(push.x, p.x), Arena.wider(push.y, p.y))
	return [push, squeezed]


## Cover shoves a mech whose parts are in it: its hull when it turns beside a container, its legs at the end of
## a stride, Tanker's tracks when they slide out. Where there is no room to crouch, it stands back up. In the air
## the legs are left alone, so a jump onto a crate is what it was. Another mech shoves it in the same way.
func _clear_body(delta: float) -> void:
	var push: Vector2 = _hull_push()[0]
	if is_on_floor():
		var feet := _feet_push(_legs, _low())
		if feet[1] or feet[0].dot(push) < -0.0004:
			ducking = false
		push = Vector2(Arena.wider(push.x, feet[0].x), Arena.wider(push.y, feet[0].y))
	_shove(push, delta, Vector3.ZERO, "")
	var met := _mech_push()
	_shove(met[0], delta, met[1].velocity if met[1] else Vector3.ZERO, "plate")
	_outline_was = outline()


## Move out of what it is in, no faster than FEET_PUSH, and slide along it as its round body would.
## `its` is how fast that thing is moving, `what` what it is made of ("" = ask the arena).
func _shove(push: Vector2, delta: float, its: Vector3, what: String) -> void:
	if push.length() < 0.0005:
		return
	# never slower than it is going itself, or it would sink in further every tick
	var step := Vector3(push.x, 0, push.y).limit_length(maxf(Tuning.FEET_PUSH, velocity.length() * 1.2) * delta)
	var out := step.normalized()
	_touch(out, (its - velocity).dot(out), global_position - out * wide(), what)
	velocity -= out * minf(velocity.dot(out), 0.0)
	var stopped := move_and_collide(step)
	if push.length() > 0.05 and stopped and absf(stopped.get_normal().y) < 0.7 and stopped.get_remainder().length() > 0.01:
		ducking = false


## What other mechs must stay out of: one box round its hull (arms, gun and all) and one round its legs or tracks.
## Each is [middle (x, z), half size, the way it faces, underside, top], in the world.
func outline() -> Array:
	var boxes := []
	for part: Array in [[model.hull_print, deg_to_rad(yaw), tall() + 1.5], [model.footprints(_low()), _legs, row().get("legs_top", LEGS_TOP)]]:
		if part[0].is_empty():
			continue
		var lo := Vector2.INF
		var hi := -Vector2.INF
		var under := INF
		for f: Array in part[0]:
			lo = lo.min(f[0] - f[1])
			hi = hi.max(f[0] + f[1])
			under = minf(under, f[2])
		var mid := global_position + Basis(Vector3.UP, part[1]) * Vector3((lo.x + hi.x) / 2.0, 0, (lo.y + hi.y) / 2.0)
		boxes.append([Vector2(mid.x, mid.z), (hi - lo) / 2.0, part[1], global_position.y + under, global_position.y + part[2]])
	return boxes


## How far its boxes are inside another mech's, as the push (x, z) that gets them out, and that mech (or null).
## The mech that moved or changed shape is the one shoved back, so neither can push the other about: if its boxes
## as they were a tick ago are in the other mech too, the other one did it, and gets YIELD_WAIT to move out first.
func _mech_push() -> Array:
	var push := Vector2.ZERO
	var met: Mech = null
	var mine := []
	var waiting := false
	for other: Mech in get_tree().get_nodes_in_group(&"mechs"):
		if other == self or global_position.distance_to(other.global_position) > far() + other.far():
			continue
		if mine.is_empty():
			mine = outline()
		var theirs := other.outline()
		var p := _out_of(mine, theirs, other)
		if p == Vector2.ZERO:
			continue
		if not _my_doing and _patience < Tuning.YIELD_WAIT * Engine.physics_ticks_per_second and _out_of(_outline_was, theirs, other) != Vector2.ZERO:
			waiting = true
			continue
		push = Vector2(Arena.wider(push.x, p.x), Arena.wider(push.y, p.y))
		met = other
	_my_doing = met != null          # until it is out again, however many ticks that takes
	_patience = _patience + 1 if waiting else 0
	return [push, met]


## The push that takes these boxes out of another mech's boxes.
func _out_of(mine: Array, theirs: Array, other: Mech) -> Vector2:
	var push := Vector2.ZERO
	for a: Array in mine:
		for b: Array in theirs:
			if a[3] >= b[4] or b[3] >= a[4]:
				continue          # one is above the other
			var p := Arena.apart(a[0], a[1], a[2], b[0], b[1], b[2])
			if p == Vector2.ZERO:
				continue
			# straight away from the other mech where that gets it out too: then two mechs that meet
			# glance off each other and slip past, as round bodies do, instead of stopping face to face
			var away := Vector2(global_position.x - other.global_position.x, global_position.z - other.global_position.z).normalized()
			var part := away.dot(p.normalized())
			if part > 0.3:
				p = away * (p.length() / part)
			push = Vector2(Arena.wider(push.x, p.x), Arena.wider(push.y, p.y))
	return push


## How far its legs can reach ahead and behind before they meet cover (metres from its middle, 9 = plenty).
func _leg_room() -> Array:
	var room := [9.0, 9.0]
	if arena == null or not is_on_floor():
		return room
	var turn := Basis(Vector3.UP, _legs)
	var space := get_world_3d().direct_space_state
	for way in 2:
		for side: float in [-1.0, 0.0, 1.0]:
			var from := global_position + turn * Vector3(side, 0.5, 0)
			var to := from + turn * Vector3(0, 0, -3.2 if way == 0 else 3.2)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, Arena.WORLD_LAYER))
			if hit:
				room[way] = minf(room[way], from.distance_to(hit.position))
	return room


# ---------- bumping into things ----------

## It is against something solid this tick. `out` points away from it, `into` is how fast it was going at it.
## A knock is heard once, as it arrives: a bash at speed, a tap when slow. `what` is what it is made of: the arena
## says, unless it is another mech ("plate").
func _touch(out: Vector3, into: float, at: Vector3, what := "") -> void:
	if arena == null:
		return
	_against = out
	_against_at = at
	_against_what = what if what else arena.stuff_at(at)
	var fresh := _knock_wait <= 0.0      # still against what it hit a moment ago, it makes no new knock
	_knock_wait = 0.35
	if into > Tuning.TAP_SPEED and fresh:
		var hard := into > Tuning.BASH_SPEED
		made_sound.emit(("bash_" if hard else "tap_") + _against_what, at, clampf(into / Tuning.SPRINT_SPEED, 0.25, 1.0))


## Sliding along what it is against, it scrapes: one scrape for every few metres, louder the faster it goes.
func _scrape(delta: float) -> void:
	_knock_wait -= delta
	if _against == Vector3.ZERO or not is_on_floor() or arena == null:
		_slid = maxf(_slid - delta * 2.0, 0.0)
		return
	var flat := Vector3(velocity.x, 0, velocity.z)
	var along := (flat - _against * flat.dot(_against)).length()
	if along > Tuning.SCRAPE_SPEED:
		_slid += along * delta
		if _slid >= Tuning.SCRAPE_EVERY:
			_slid = 0.0
			made_sound.emit("scrape_" + _against_what, _against_at, clampf(along / Tuning.SPRINT_SPEED, 0.25, 1.0))
	_against = Vector3.ZERO


## Find what the crosshair is on, then point the gun at that spot.
func _aim() -> void:
	var c := camera_transform()
	var dir := -c.basis.z
	# start level with the mech, so cover behind it is ignored
	var from: Vector3 = c.origin + dir * (cam.offset.z + 2.5)
	var hit := ray(from, c.origin + dir * 150.0)
	aim_point = hit.position if hit else c.origin + dir * 100.0
	on_target = hit and hit.collider in foes
	_find_help(c, from, hit.collider if on_target else null)
	if not on_target:
		# Aiming beside a mech (to lead it, say): the shot crosses the crosshair at that mech's
		# distance. Otherwise it would cross far behind, on the back wall, and pass the mech
		# to one side of the crosshair. This is not aim assist: nothing is pulled towards the mech.
		var limit := c.origin.distance_to(aim_point) - 1.0
		var nearest := deg_to_rad(Tuning.MEET_CONE)
		for f: Mech in foes:
			var to := f.chest() - c.origin
			var depth := to.dot(dir)
			if f.alive and depth > cam.offset.z + 4.0 and depth < limit and dir.angle_to(to) < nearest:
				nearest = dir.angle_to(to)
				aim_point = c.origin + dir * depth
	blocked = null
	var way := ray(gun_pivot(), aim_point)
	if way and not way.collider is Mech and way.position.distance_to(aim_point) > 1.0:
		blocked = way.position


## Aim assist: which mech the crosshair is near enough to be helped with, and how near.
## `on` is the mech it is on already, or null.
func _find_help(c: Transform3D, from: Vector3, on: Mech) -> void:
	_help_to = null
	_near = 0.0
	var cone: float = input.assist().cone
	if cone <= 0.0:
		return
	for f: Mech in foes:
		if not f.alive:
			continue
		var to := f.chest() - c.origin
		# from the crosshair to the edge of the mech, in degrees
		var gap := 0.0 if f == on else maxf(rad_to_deg((-c.basis.z).angle_to(to) - atan(f.wide() / to.length())), 0.0)
		var near := 1.0 - gap / cone
		# never through cover: both the player and the gun must have a clear line to it
		if near > _near and (f == on or (_clear(from, f) and _clear(gun_pivot(), f))):
			_near = near
			_help_to = f


func _clear(from: Vector3, f: Mech) -> bool:
	var see := ray(from, f.chest())
	return see and see.collider == f


## Aim assist: how far the crosshair is drawn to the mech this frame, in degrees (x = right, y = up).
## Only while the player is moving or aiming, never against the way they turn, and it lets go once
## the crosshair is on the mech, so it doesn't lock on.
func _pull(turn: Vector2, delta: float) -> Vector2:
	if _help_to == null or on_target or not can_act or not _help_to.alive or (turn == Vector2.ZERO and input.move == Vector2.ZERO):
		return Vector2.ZERO
	var c := camera_transform()
	var to := c.basis.inverse() * (_help_to.chest() - c.origin)
	var way := Vector2(rad_to_deg(atan2(to.x, -to.z)), rad_to_deg(atan2(to.y, -to.z)))
	if way.dot(turn) < 0.0:
		return Vector2.ZERO
	return way.limit_length(input.assist().pull * _near * delta)


## The reload button fills whatever isn't full, on both sides. Each takes its own time, and can't fire until it is done.
func _reload(delta: float, free: bool) -> void:
	if not free:
		return
	var heard := false
	for i in 2:
		if full(i) == 0:
			continue
		if reloads[i] > 0.0:
			reloads[i] -= delta
			if reloads[i] <= 0.0:
				reloads[i] = 0.0
				loads[i] = full(i)
				input.rumble(0.3, 0.2, 0.08)
				made_sound.emit("loaded", muzzle_of(i), 1.0)
		elif input.reload and loads[i] < full(i):
			reloads[i] = Tuning.RELOAD_TIME if sides[i] == BLASTER else Tuning.ROCKET_RELOAD
			if not heard:      # one sound when both start together
				made_sound.emit("reload", muzzle_of(i), 1.0)
			heard = true


## Empty: one dull click for each pull of the trigger. It only reloads when the player says so.
func _ready_to_fire(i: int, delta: float, free: bool) -> bool:
	_gaps[i] -= delta
	if not pulled(i):
		_clicks[i] = false
	if not free or reloads[i] > 0.0 or not pulled(i) or _gaps[i] > 0.0:
		return false
	if loads[i] <= 0:
		if not _clicks[i]:
			_clicks[i] = true
			made_sound.emit("empty", muzzle_of(i), 1.0)
		return false
	loads[i] -= 1
	return true


## A blaster.
func _shoot(i: int, delta: float, free: bool) -> void:
	if not _ready_to_fire(i, delta, free):
		return
	_gaps[i] = Tuning.SHOT_GAP
	# if the barrel pokes into cover, the shot starts (and stops) at that cover
	made_sound.emit("shot", muzzle_of(i), 1.0)
	shots.fire(self, pivot(i), muzzle_of(i), aim_point)


## A rocket pod.
func _launch(i: int, delta: float, free: bool) -> void:
	if not _ready_to_fire(i, delta, free):
		return
	_gaps[i] = Tuning.ROCKET_GAP
	input.rumble(0.5, 0.3, 0.15)
	made_sound.emit("rocket", muzzle_of(i), 1.0)
	shots.launch(self, pivot(i), muzzle_of(i), aim_point)


## A hammer or a fist. The arm goes back (time to see it and dodge), then the swing throws the mech forward and the blow
## lands on whatever is in front of it. Holding the trigger swings again. With one on each side they take turns, so two
## lunges never add up. shots.gd decides what it hits.
func _hammer(i: int, delta: float, free: bool) -> void:
	if not free:
		swings[i] = -1.0
		return
	var m := model.blow(i)
	if swings[i] < 0.0:
		var other: float = swings[1 - i]
		var busy: bool = other >= 0.0 and other < model.blow(1 - i).windup + model.blow(1 - i).strike
		if pulled(i) and not busy:
			swings[i] = 0.0
			_lunges[i] = false
			_strucks[i] = false
			made_sound.emit("hammer_swing", chest(), m.loud)
		return
	swings[i] += delta
	if swings[i] >= m.windup and not _lunges[i]:
		_lunges[i] = true
		# by sight: straight ahead of the mech, the way its body faces. The crosshair is for guns; the camera looks past
		# the mech's shoulder, so close up the crosshair's target is well off to one side of where the hammer looks to land
		_swing_way = Basis(Vector3.UP, deg_to_rad(yaw)) * Vector3.FORWARD
		velocity += _swing_way * m.lunge
		_slide = m.strike      # its feet let it go for the length of the swing
	if swings[i] >= m.windup + m.strike and not _strucks[i]:
		_strucks[i] = true
		if shots.hammer(self, _swing_way, m):
			input.rumble(0.8 * m.loud, 0.8 * m.loud, 0.2)
	if swings[i] >= m.windup + m.strike + m.rest:
		swings[i] = -1.0


## A side's swinging hammer head (or fist) is in cover or in another mech. With no side given: the first that swings.
func _hammer_met(hull: float, i := -1) -> bool:
	if i < 0:
		i = _melee_side()
	var turn := Basis(Vector3.UP, hull)
	var among: Variant = arena.near(global_position, far()) if arena else null
	for f: Array in model.strike_print(i, hull):
		var mid3 := global_position + turn * Vector3(f[0].x, 0, f[0].y)
		var mid := Vector2(mid3.x, mid3.z)
		var under: float = global_position.y + f[2]
		if among != null and arena.push_out(mid, f[1], hull, under, 0.05, among).length() > 0.02:
			return true
		for other: Mech in get_tree().get_nodes_in_group(&"mechs"):
			if other == self or not other.alive or global_position.distance_to(other.global_position) > far() + other.far():
				continue
			for b: Array in other.outline():
				if under < b[4] and under + 1.0 > b[3] and Arena.apart(mid, f[1], hull, b[0], b[1], b[2]).length() > 0.02:
					return true
	return false


## A hammer and a fist are solid: the arm stops where it met something, and the blow lands there and then. If it lands
## on nothing that a blow can hurt (a container, a wall), it rings off it.
func _stop_hammer(i: int, hull: float) -> void:
	var m := model.blow(i)
	var lo := 0.0
	var hi: float = model.stops[i]
	for k in 6:
		model.stops[i] = (lo + hi) / 2.0
		model.swing_arm(i, swings[i])
		if _hammer_met(hull, i):
			hi = model.stops[i]
		else:
			lo = model.stops[i]
	model.stops[i] = lo
	model.swing_arm(i, swings[i])
	if _lunges[i] and not _strucks[i]:
		_strucks[i] = true
		swings[i] = maxf(swings[i], m.windup + m.strike)
		velocity -= _swing_way * maxf(velocity.dot(_swing_way), 0.0)
		if not shots.hammer(self, _swing_way, m):
			shots.clang(self, model.strike_at(i), _swing_way, m.loud)
		input.rumble(0.8 * m.loud, 0.8 * m.loud, 0.2)


## The first thing between two spots (cover or another mech), or nothing.
func ray(from: Vector3, to: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to, Arena.WORLD_LAYER | Arena.MECH_LAYER | Arena.HIT_LAYER, _mine)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit and hit.collider.has_meta("mech"):
		hit.collider = hit.collider.get_meta("mech")      # a part of a mech counts as that mech
	return hit


## A hit makes a mech flinch (flash and rumble) but never stops it moving.
func take_hit(damage: float, by: Mech) -> void:
	if not (alive and can_act) or (by and by.team == team):
		return
	health = maxf(health - damage, 0.0)
	if by:
		hit_from = by.global_position
	hit_flash = Tuning.HIT_GLOW
	input.rumble(0.2, 0.5, 0.12)
	if by:
		by.hit_mark = 0.15
	was_hit.emit(self, by, damage)
	if health <= 0.0:
		alive = false
		input.rumble(0.6, 1.0, 0.5)
		made_sound.emit("knock_out", global_position, 1.0)
		knocked_out.emit(self, by)


## Shut down in team mode: with a working teammate beside it for REBOOT_TIME it gets up again, with part of its health.
## The teammate can go on moving and shooting. Without them the restart runs back down.
func _restart(delta: float) -> void:
	if alive or not can_act or mates.is_empty():
		return
	var helped := mates.any(func(m: Mech): return m.alive and m.global_position.distance_to(global_position) < Tuning.REBOOT_REACH)
	reboot = clampf(reboot + (delta if helped else -delta) / Tuning.REBOOT_TIME, 0.0, 1.0)
	if reboot >= 1.0:
		restart_now()


func restart_now() -> void:
	reboot = 0.0
	alive = true
	health = max_health * Tuning.REBOOT_HEALTH
	input.rumble(0.6, 0.6, 0.4)
	stomped.emit(global_position, 0.5)
	made_sound.emit("reboot", global_position, 1.0)
	rebooted.emit(self)


## A blast throws a mech back and its feet grip less for a moment, so it slides. It is never stunned: it can still
## steer, jump, dodge and shoot.
func shove(push: Vector3) -> void:
	if not alive:
		return
	velocity += push
	_slide = Tuning.SHOVE_SLIDE


## A blast thumps its player's camera and controller. strength: 0 to 1.
func jolt(strength: float) -> void:
	if strength > kick:
		kick = strength
		input.rumble(0.7 * strength, strength, 0.3)


# ---------- looks ----------

func _pose(delta: float) -> void:
	var hull := deg_to_rad(yaw)
	var flat := Vector2(velocity.x, velocity.z)
	var speed := flat.length()
	var legs := _legs
	_run = move_toward(_run, clampf((speed - Tuning.WALK_SPEED) / (Tuning.SPRINT_SPEED - Tuning.WALK_SPEED), 0.0, 1.0) if not dodging else 0.0, delta * 6.0)
	if dodging:
		speed = 0.0                # it is thrown sideways: the legs don't walk or turn
	elif speed > 0.5:
		# legs face the way it walks; walking backwards they stay facing forward
		var to := atan2(-flat.x, -flat.y)
		if absf(angle_difference(to, hull)) > PI / 2.0 + 0.1:
			to += PI
			speed = -speed
		# beside cover they turn no faster than the cover can slide the mech out of their way
		var step := minf(delta * 10.0, 1.0)
		var now: float = _feet_push(_legs, _low())[0].length() + 0.06
		while step > 0.02 and _feet_push(lerp_angle(_legs, to, step), _low())[0].length() > now:
			step *= 0.5
		_legs = lerp_angle(_legs, to, step)
	else:
		# standing still they turn to face the way the hull does, but never into cover
		var to := lerp_angle(_legs, hull, minf(delta * 4.0, 1.0))
		if to == _legs or _feet_push(to, _low())[0].length() <= _feet_push(_legs, _low())[0].length() + 0.0005:
			_legs = to
	var turned := angle_difference(legs, _legs)
	var before := floori(_stride / PI + 0.5)
	# turning on the spot it shuffles its feet round
	_stride += speed * delta * model.gait(_run) + (absf(turned) * 2.5 if absf(speed) <= 0.5 else 0.0)
	# a foot comes down each time the legs are furthest apart
	if floori(_stride / PI + 0.5) != before and is_on_floor() and alive and absf(speed) > 1.5:
		made_sound.emit(model.step_sound, global_position, minf(absf(speed) / Tuning.WALK_SPEED, 1.4))
	_fall = move_toward(_fall, 0.0 if alive else 1.0, delta * 2.2)
	if is_on_floor():
		_floor_y = global_position.y
	model.pose(delta, {
		"hull": hull, "legs": _legs, "phase": _stride, "speed": absf(speed) / Tuning.WALK_SPEED,
		"turning": absf(turned) / maxf(delta, 0.001), "crouch": _crouch, "on_floor": is_on_floor(),
		"up": velocity.y, "run": _run, "duck": _low(), "back": speed < 0.0, "above": maxf(global_position.y - _floor_y, 0.0), "fall": _fall, "glow": 0.45 * hit_flash / Tuning.HIT_GLOW, "dodge": dodging,
		"room": _leg_room(),
	})
	if alive:
		for i in 2:
			if model.mounts[i]:
				model.point(i, aim_point)
				# it tips up while it reloads, so the other player can see it too
				_tips[i] = move_toward(_tips[i], 1.0 if reloads[i] > 0.25 else 0.0, delta * 4.0)
				model.mounts[i].rotation.x -= RELOAD_TIP * smoothstep(0.0, 1.0, _tips[i])
				if sides[i] == ROCKETS:
					model.show_rockets(i, loads[i])
	model.measure(hull, _legs)
	if alive:
		for i in 2:
			if strikes(sides[i]):
				# after measuring: cover doesn't shove the mech back for a swing, it stops the hammer
				model.swing_arm(i, swings[i])
				if swings[i] >= model.blow(i).windup and _hammer_met(hull, i):
					_stop_hammer(i, hull)
	for i in _parts.size():
		_parts[i].global_transform = model.solid_at(i)
