class_name Mech
extends CharacterBody3D
## A simple test mech made of plain shapes, about 5 m tall. Forward is -Z.
## The hull turns to where the player looks and the legs turn to where they walk.
## The gun sits on the right shoulder, and shots leave from its barrel.

signal was_hit(mech: Mech, by: Mech, damage: float)
signal stomped(at: Vector3, strength: float)     # took off or landed
signal made_sound(what: String, at: Vector3, strength: float)
signal knocked_out(mech: Mech, by: Mech)

const HIP := 2.6                                 # height of the hips
const CHEST := Vector3(0, 3.1, 0)
const GUN_PIVOT := Vector3(1.25, 4.35, 0.1)     # on the hull
const BARREL := 1.9                              # from the pivot to the end of the barrel

var pid := 0
var team := 0                      # shots from the same team do nothing
var colour := Color.WHITE
var input := PlayerInput.new()
var foes: Array = []               # the mechs this one fights
var shots: Shots                   # who draws and moves the bullets
var cam: Dictionary = Tuning.CAM_SPLIT

var max_health := Tuning.HEALTH
var health := Tuning.HEALTH
var alive := true
var can_act := false               # false during the countdown
var yaw := 0.0                     # degrees
var pitch := Tuning.PITCH_START

var heat := 0.0
var overheat_left := 0.0
var _gap := 0.0
var _cool_wait := 0.0

var aim_point := Vector3.ZERO      # where the shots are going
var on_target := false             # the crosshair is on another mech
var blocked = null                 # a spot where cover stops the shot early, or null
var hit_flash := 0.0               # this mech was just hit
var hit_from := Vector3.ZERO       # where the mech that hit it was standing
var hit_mark := 0.0                # this mech's shot just hit

var _wind_up := 0.0                # legs bending before a jump
var _landed := 0.0                 # how hard the last landing was (0 to 1), fading out
var _crouch := 0.0                 # how much shorter the legs are (0 to 1)
var _cam_y := 0.0                  # the height the camera follows

var _hull: Node3D
var _legs: Node3D
var _leg := []
var _gun: Node3D
var _body_mat: StandardMaterial3D
var _stride := 0.0
var _fall := 0.0


func _ready() -> void:
	collision_layer = Arena.MECH_LAYER
	collision_mask = Arena.WORLD_LAYER | Arena.MECH_LAYER
	var shape := CollisionShape3D.new()
	shape.shape = CapsuleShape3D.new()
	shape.shape.radius = 1.3
	shape.shape.height = 5.0
	shape.position.y = 2.5
	add_child(shape)
	_build()


## Back to full health at a start spot, with the crosshair on `look_at_point`.
func reset(at: Vector3, look_at_point: Vector3) -> void:
	position = at
	velocity = Vector3.ZERO
	health = max_health
	alive = true
	heat = 0.0
	overheat_left = 0.0
	_gap = 0.0
	hit_flash = 0.0
	hit_mark = 0.0
	_fall = 0.0
	_wind_up = 0.0
	_landed = 0.0
	_crouch = 0.0
	_cam_y = at.y
	look_towards(look_at_point)
	_legs.rotation.y = deg_to_rad(yaw)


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
	var dip := Tuning.CAM_DIP * _landed * _landed
	var at: Vector3 = Vector3(global_position.x, _cam_y + Tuning.CAM_PIVOT - dip, global_position.z) + b * cam.offset
	at.y = maxf(at.y, 0.6)
	return Transform3D(b, at)


func _process(delta: float) -> void:
	if alive:
		var slow := Tuning.HELP_SLOW if on_target else 1.0
		var turn := input.look(delta, slow)
		yaw = wrapf(yaw - turn.x, -180.0, 180.0)
		pitch = clampf(pitch + turn.y, Tuning.PITCH_DOWN, Tuning.PITCH_UP)
	else:
		input.mouse = Vector2.ZERO
	hit_flash = maxf(hit_flash - delta, 0.0)
	hit_mark = maxf(hit_mark - delta, 0.0)
	_pose(delta)


func _physics_process(delta: float) -> void:
	input.poll()
	var free := alive and can_act
	var want := Vector3.ZERO
	if free:
		want = Basis(Vector3.UP, deg_to_rad(yaw)) * Vector3(input.move.x, 0, -input.move.y) * Tuning.WALK_SPEED * lerpf(1.0, Tuning.LAND_SLOW, _landed)
	var grip := Tuning.ACCEL * delta * (1.0 if is_on_floor() else Tuning.AIR_CONTROL)
	var flat := Vector3(velocity.x, 0, velocity.z).move_toward(want, grip)
	var pull := Tuning.GRAVITY_UP if velocity.y > 0.0 else Tuning.GRAVITY_DOWN
	velocity = Vector3(flat.x, velocity.y - pull * delta, flat.z)
	_jump(delta, free)
	var was_up := not is_on_floor()
	var drop := -velocity.y
	move_and_slide()
	if was_up and is_on_floor() and drop > 5.0:
		_landed = clampf(drop / Tuning.LAND_HARD, 0.0, 1.0)
		input.rumble(0.4 * _landed, _landed, 0.18)
		stomped.emit(global_position, _landed)
		made_sound.emit("land", global_position, _landed)
	_landed = maxf(_landed - delta / Tuning.LAND_TIME, 0.0)
	_cam_y = lerpf(_cam_y, global_position.y, 1.0 - exp(-delta / Tuning.CAM_LAG))
	_aim()
	_shoot(delta, free)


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
	_crouch = move_toward(_crouch, bend, delta * (6.0 if bend > _crouch else 3.5))


# ---------- aiming and shooting ----------

func gun_pivot() -> Vector3:
	return global_position + Basis(Vector3.UP, deg_to_rad(yaw)) * GUN_PIVOT - Vector3(0, _crouch * HIP, 0)


func muzzle() -> Vector3:
	return gun_pivot() + (aim_point - gun_pivot()).normalized() * BARREL


## Find what the crosshair is on, then point the gun at that spot.
func _aim() -> void:
	var c := camera_transform()
	var dir := -c.basis.z
	# start level with the mech, so cover behind it is ignored
	var from: Vector3 = c.origin + dir * (cam.offset.z + 2.5)
	var hit := ray(from, c.origin + dir * 150.0)
	on_target = false
	aim_point = hit.position if hit else c.origin + dir * 100.0
	if hit and hit.collider in foes:
		on_target = true
	elif not input.used_mouse:
		# light aim help: nearly on a mech counts as partly on it
		for f: Mech in foes:
			if not f.alive:
				continue
			var chest := f.global_position + CHEST
			if rad_to_deg(dir.angle_to(chest - c.origin)) < Tuning.HELP_CONE:
				var see := ray(gun_pivot(), chest)
				if see and see.collider == f:
					on_target = true
					# compare at the same distance, or the floor behind would pull the shot
					var same := c.origin + dir * (chest - c.origin).dot(dir)
					aim_point = same.lerp(chest, Tuning.HELP_PULL)
					break
	if not on_target:
		# Aiming beside a mech (to lead it, say): the shot crosses the crosshair at that mech's
		# distance. Otherwise it would cross far behind, on the back wall, and pass the mech
		# to one side of the crosshair. This is not aim help: nothing is pulled towards the mech.
		var limit := c.origin.distance_to(aim_point) - 1.0
		var nearest := deg_to_rad(Tuning.MEET_CONE)
		for f: Mech in foes:
			var to := f.global_position + CHEST - c.origin
			var depth := to.dot(dir)
			if f.alive and depth > cam.offset.z + 4.0 and depth < limit and dir.angle_to(to) < nearest:
				nearest = dir.angle_to(to)
				aim_point = c.origin + dir * depth
	blocked = null
	var way := ray(gun_pivot(), aim_point)
	if way and not way.collider is Mech and way.position.distance_to(aim_point) > 1.0:
		blocked = way.position


func _shoot(delta: float, free: bool) -> void:
	_gap -= delta
	_cool_wait -= delta
	if overheat_left > 0.0:
		overheat_left -= delta
		heat = 100.0 * maxf(overheat_left, 0.0) / Tuning.OVERHEAT_TIME
		return
	if _cool_wait <= 0.0:
		heat = maxf(heat - Tuning.COOL_RATE * delta, 0.0)
	if not (free and input.fire and _gap <= 0.0):
		return
	_gap = Tuning.SHOT_GAP
	_cool_wait = Tuning.COOL_DELAY
	heat += Tuning.HEAT_PER_SHOT
	if heat >= 100.0:
		overheat_left = Tuning.OVERHEAT_TIME
		made_sound.emit("too_hot", muzzle(), 1.0)
	# if the barrel pokes into cover, the shot starts (and stops) at that cover
	made_sound.emit("shot", muzzle(), 1.0)
	shots.fire(self, gun_pivot(), muzzle(), aim_point)


## The first thing between two spots (cover or another mech), or nothing.
func ray(from: Vector3, to: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to, Arena.WORLD_LAYER | Arena.MECH_LAYER, [get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(q)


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


# ---------- looks ----------

func _pose(delta: float) -> void:
	_hull.rotation.y = deg_to_rad(yaw)
	var local := _hull.global_transform.affine_inverse() * aim_point - GUN_PIVOT
	if local.length() > 0.1:
		_gun.rotation = Vector3(atan2(local.y, Vector2(local.x, local.z).length()), atan2(-local.x, -local.z), 0)
	var flat := Vector2(velocity.x, velocity.z)
	var speed := flat.length()
	if speed > 0.5:
		# legs face the way it walks; walking backwards they stay facing forward
		var to := atan2(-flat.x, -flat.y)
		if absf(angle_difference(to, _hull.rotation.y)) > PI / 2.0 + 0.1:
			to += PI
			speed = -speed
		_legs.rotation.y = lerp_angle(_legs.rotation.y, to, minf(delta * 10.0, 1.0))
	else:
		_legs.rotation.y = lerp_angle(_legs.rotation.y, _hull.rotation.y, minf(delta * 4.0, 1.0))
	var before := floori(_stride / PI + 0.5)
	_stride += speed * delta * 1.1
	# a foot comes down each time the legs are furthest apart
	if floori(_stride / PI + 0.5) != before and is_on_floor() and alive and absf(speed) > 1.5:
		made_sound.emit("step", global_position, absf(speed) / Tuning.WALK_SPEED)
	var swing := clampf(absf(speed) / Tuning.WALK_SPEED, 0.0, 1.0) * 0.55
	if not is_on_floor():
		swing = 0.25
	for i in 2:
		_leg[i].rotation.x = sin(_stride + i * PI) * swing
	_body_mat.albedo_color = colour.lerp(Color.WHITE, 0.45 * hit_flash / Tuning.HIT_GLOW)
	_fall = move_toward(_fall, 0.0 if alive else 1.0, delta * 2.2)
	var tip := _fall * _fall * 1.45
	var axis := Basis(Vector3.UP, _legs.rotation.y)
	for n: Node3D in [_hull, _legs]:
		n.position = axis * Vector3(0, 0, tip * 0.2)
	_hull.rotation.x = -tip * 0.55
	var hip := HIP * (1.0 - _crouch) - _fall * 1.7
	_hull.position.y = hip
	_legs.rotation.x = tip * 0.6
	_legs.position.y = hip
	_legs.scale.y = 1.0 - _crouch      # shorter legs, feet still on the floor


func _build() -> void:
	_body_mat = _mat(colour)
	var dark := _mat(Color("2d3038"))
	var steel := _mat(Color("8d949f"))
	_legs = Node3D.new()
	_legs.position.y = HIP
	add_child(_legs)
	_box(_legs, Vector3(1.6, 0.6, 0.9), Vector3.ZERO, dark)
	for s in [-1.0, 1.0]:
		var leg := Node3D.new()
		leg.position = Vector3(s * 0.75, 0, 0)
		_legs.add_child(leg)
		_leg.append(leg)
		_box(leg, Vector3(0.6, 1.4, 0.8), Vector3(0, -0.6, 0), _body_mat)
		_box(leg, Vector3(0.5, 1.2, 0.6), Vector3(0, -1.7, 0.1), dark)
		_box(leg, Vector3(0.8, 0.35, 1.5), Vector3(0, -2.4, -0.15), steel)
	_hull = Node3D.new()
	_hull.position.y = HIP
	add_child(_hull)
	_box(_hull, Vector3(2.0, 1.7, 2.1), Vector3(0, 1.15, 0), _body_mat)
	_box(_hull, Vector3(1.4, 0.55, 0.2), Vector3(0, 1.45, -1.1), _mat(Color("16181f")))     # window: shows which way it faces
	_box(_hull, Vector3(1.0, 0.7, 0.4), Vector3(0, 1.1, 1.2), dark)
	for s in [-1.0, 1.0]:
		_box(_hull, Vector3(0.5, 1.3, 0.7), Vector3(s * 1.3, 0.9, 0), dark)
		_box(_hull, Vector3(0.45, 0.45, 1.3), Vector3(s * 1.3, 0.35, -0.5), _body_mat)
	_gun = Node3D.new()
	_hull.add_child(_gun)
	_gun.position = GUN_PIVOT - Vector3(0, HIP, 0)
	_box(_gun, Vector3(0.6, 0.6, 1.2), Vector3.ZERO, steel)
	_box(_gun, Vector3(0.26, 0.26, 1.5), Vector3(0, 0, -1.15), dark)


func _box(to: Node3D, size: Vector3, at: Vector3, m: Material) -> void:
	var i := MeshInstance3D.new()
	i.mesh = BoxMesh.new()
	i.mesh.size = size
	i.position = at
	i.material_override = m
	to.add_child(i)


func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.6
	return m
