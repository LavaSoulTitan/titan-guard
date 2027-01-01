class_name MechModel
extends Node3D
## How a mech looks and moves its legs, arms and gun. This one is the Rustback; a mech that moves another way
## (TankerModel) extends it and has its own setup(), pose() and reset(). Looks only: walking speed, jumps and
## shots are decided in mech.gd, and nothing here changes them.
##
## The model is 12 rigid pieces that turn on their joints. The walk is worked out while
## playing instead of being recorded: each foot is told where to be, and the hip, knee and
## ankle follow. That way a foot on the floor stays put however fast the mech is walking.

const RUSTBACK := preload("res://models/rustback.glb")
const SIZE := 30.0                 # the model is toy size; this makes it about 5 m tall
const HIP := 2.6                   # height of the hips standing still
const THIGH := 0.033 * SIZE        # hip to knee
const SHIN := 0.042 * SIZE         # knee to ankle
const ANKLE := 0.45                # height of the ankle when the foot is flat
const TOE := 0.75                  # the foot rolls over this point, this far ahead of the ankle
const HEEL := 0.5
const KNEE_MAX := 2.5              # radians; tighter than this and the leg plates cut into each other

# Walking. All guesses until playtested.
const STRIDE := 1.1                # radians of the walk for each metre covered
const RUN_DOWN := 0.26             # sprinting, a foot is on the floor for this part of each stride (walking: half)
const RUN_DROP := 0.12             # and the hips ride this much lower still
const FOOT_FRONT := 1.0            # a foot reaches this far ahead of its ankle, and this far behind
const FOOT_BACK := 0.6
const STEP_FRONT := 1.1            # how far ahead of the hips a foot comes down
const STEP_LIFT := 0.35            # how high a foot swings
const WALK_DROP := 0.24            # the hips ride this much lower while walking
const WALK_BOB := 0.09             # and sink this much more as each foot takes the weight
const ARM_SWING := 0.32
# Sprinting. The hips drop onto the leading leg and are thrown up again between steps.
const RUN_BOB := 0.17
const RUN_LEAN := 0.26             # radians the body leans into a sprint
const RUN_LIFT := 0.62             # how much higher a foot swings: a heel kick, then a high knee
const RUN_ARMS := 0.75

const GUN_POST := 0.45             # from the shoulder up to the middle of the gun
const POD_UP := Vector3(0.05, 1.15, 0)  # from the left shoulder joint up to where the rocket pod turns
const POD_BARREL := 0.9            # from there to the front of the pod

var hull: Node3D
var foot: Array = []               # left, right
## What each side carries, rows of Mech.PARTS: [left, right]. Set it before setup.
var sides := [Mech.ROCKETS, Mech.BLASTER]
var mounts: Array = [null, null]   # the blaster or rocket pod on each side: what turns to aim
var heads: Array = [null, null]    # the head of the hammer on each side
var spots := [Vector3.ZERO, Vector3.ZERO]   # where each side's blaster or pod turns, from the mech's feet; its shots start from here
var reach := [0.0, 0.0]            # from there to its front end
var gun_place := Mech.GUN_PIVOT    # where a blaster on the right turns (x = right); one on the left is mirrored
var hull_print: Array = []         # [middle, half size, underside] of each piece of the hull seen from above, turned with it (see measure)
var _legs_print: Array = []
var _hull_bits: Array = []         # [piece, its corners] for measure
var _leg_bits: Array = []
var barrel := Mech.BARREL          # from there to the end of the barrel
var _noses: Array = [[], []]       # the rockets you can see in each side's pod
# The first of each that it carries, for code that only cares about one (the computer's mechs, the tests).
var left: int:
	get: return sides[0]
	set(v): sides[0] = v
var gun: Node3D:
	get: return _first(mounts, Mech.BLASTER)
var pod: Node3D:
	get: return _first(mounts, Mech.ROCKETS)
var hammer: Node3D:
	get: return _first(heads, Mech.HAMMER)
var gun_at: Vector3:
	get: return spots[sides.find(Mech.BLASTER)] if sides.has(Mech.BLASTER) else gun_place
var pod_at: Vector3:
	get: return spots[maxi(sides.find(Mech.ROCKETS), 0)]
var swing_stop: float:
	get: return stops[maxi(sides.find(Mech.HAMMER), 0)]
var step_sound := "step"          # what is heard each time gait() has gone half way round
var _pelvis: Node3D
var _thigh: Array = []
var _shin: Array = []
var _arm: Array = []
var _forearm: Array = []
var _paint: StandardMaterial3D
var _light: ShaderMaterial          # the tablet's one simple paint for the whole mech
var _blob: MeshInstance3D          # and the shadow under it
var _colour: Color
var _walk := 0.0                   # 0 standing, 1 walking
var _turn := 0.0                   # stepping on the spot while the legs turn
var _air := 0.0                    # 0 on the floor, 1 jumping
var _lean := 0.0
var _rise := 0.0                   # 1 going up, 0 coming down

static var _wear: NoiseTexture2D


## Radians of the walk for each metre covered. A sprint has longer strides, with both feet off the floor between them.
static func stride(run: float) -> float:
	return STRIDE * 2.0 * lerpf(0.5, RUN_DOWN, run)


## How far round its movement a metre takes it (radians). A mech with no legs has its own.
func gait(run: float) -> float:
	return stride(run)


## Parts that stick out of the column mech.gd lets shots hit, so a shot at them would fly through what you
## see: the corner points of a solid shape for each. solid_at() says where each is now. The Rustback has none.
func solids() -> Array:
	return []


func solid_at(_i: int) -> Transform3D:
	return global_transform


## Where its legs are, seen from above, so mech.gd can keep them out of the cover: [middle, half size, underside]
## for each piece, metres, x to its right and y behind it, turned with its legs. `duck` is how far it has crouched.
## The Rustback's are measured from its legs as they are now (see measure).
func footprints(_duck: float) -> Array:
	return _legs_print


## Measure where every piece of the hull (arms, gun and all) and of the legs is now, seen from above. mech.gd calls
## this after pose() with the ways the hull and the legs face (radians).
func _first(of: Array, part: int) -> Node3D:
	var i := sides.find(part)
	return of[i] if i >= 0 else null


func measure(hull_turn: float, legs_turn: float) -> void:
	hull_print = _prints_of(_hull_bits, hull_turn)
	_legs_print = _prints_of(_leg_bits, legs_turn)


## The box round each of some pieces, from the mech's feet, turned by `turn`: [middle, half size, underside].
func _prints_of(bits: Array, turn: float) -> Array:
	var from := Transform3D(Basis(Vector3.UP, turn), get_parent().global_position).affine_inverse()
	var prints := []
	for bit: Array in bits:
		var to: Transform3D = from * bit[0].global_transform
		var lo := Vector3.INF
		var hi := -Vector3.INF
		for corner: Vector3 in bit[1]:
			var p := to * corner
			lo = lo.min(p)
			hi = hi.max(p)
		prints.append([Vector2(lo.x + hi.x, lo.z + hi.z) / 2.0, Vector2(hi.x - lo.x, hi.z - lo.z) / 2.0, lo.y])
	return prints


## Remember the corners of every stiff piece, sorted into those that turn with the hull and the rest (the legs).
## Call it before the tablet joins the pieces up.
func _note_pieces(body: Node3D, legs := true) -> void:
	for m: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		if _gone(m, body):
			continue               # the arm a rocket pod replaced isn't there to bump into anything
		# a part built in code hangs on the piece that moves it, and the tablet swaps it for a joined one
		var piece: Node3D = m.get_parent() if m.material_override else m
		var corners := PackedVector3Array()
		var box := m.mesh.get_aabb()
		for i in 8:
			corners.append(box.get_endpoint(i) if piece == m else m.transform * box.get_endpoint(i))
		if hull == piece or hull.is_ancestor_of(piece):
			_hull_bits.append([piece, corners])
		elif legs:
			_leg_bits.append([piece, corners])


## A piece that was taken off, or is on something that was.
func _gone(m: Node3D, body: Node3D) -> bool:
	var n: Node = m
	while n and n != body:
		if n is Node3D and not n.visible:
			return true
		n = n.get_parent()
	return false


func reset() -> void:
	_rest_mounts()
	_walk = 0.0
	_lean = 0.0


func setup(colour: Color) -> void:
	_colour = colour
	var body := RUSTBACK.instantiate()
	body.scale = Vector3.ONE * SIZE
	body.rotation.y = PI            # the model looks along +Z, the game along -Z
	add_child(body)
	_pelvis = body.find_child("Pelvis")
	hull = body.find_child("Hull")
	for side in ["Left", "Right"]:
		_thigh.append(body.find_child("Thigh" + side))
		_shin.append(body.find_child("Shin" + side))
		foot.append(body.find_child("Foot" + side))
		_arm.append(body.find_child("UpperArm" + side))
		_forearm.append(body.find_child("Forearm" + side))
	_paint = _worn(colour)
	var looks := {"Olive": _paint, "Dark": _worn(Color("2b2c33")), "Orange": _worn(Color("d9822b"))}
	for m: MeshInstance3D in body.find_children("*", "MeshInstance3D"):
		for i in m.mesh.get_surface_count():
			var look: String = m.mesh.surface_get_material(i).resource_name
			if looks.has(look):
				m.set_surface_override_material(i, looks[look])
	for i in 2:
		match sides[i]:
			Mech.BLASTER: _build_gun(i, looks.Dark, looks.Orange)
			Mech.ROCKETS: _build_pod(i, looks.Dark, looks.Orange)
			Mech.HAMMER: _build_hammer(i, looks.Dark, looks.Orange, 1.17)
	_rest_mounts()
	_note_pieces(body)
	if Tablet.on:
		_light = Tablet.lighten(self, _paint)
		_blob = Tablet.blob()
		add_child(_blob)


## Put every piece in its place. Angles are radians, `phase` is how far through the walk it is,
## `speed` is 0 to 1, `turning` how fast the legs turn, `crouch` how much shorter the legs
## are, `run` 0 (walking) to 1 (sprinting), `duck` 0 to 1 crouched, `back` walking backwards, `above` how far it is off the floor it jumped from,
## `room` the metres clear of cover ahead of and behind its legs.
func pose(delta: float, m: Dictionary) -> void:
	_walk = move_toward(_walk, clampf(m.speed * 4.0, 0.0, 1.0), delta * 6.0)
	_turn = move_toward(_turn, 0.0 if m.speed > 0.05 else clampf(m.turning, 0.0, 1.0), delta * 5.0)
	_air = move_toward(_air, 0.0 if m.on_floor else 1.0, delta * (10.0 if m.on_floor else 8.0))
	_rise = move_toward(_rise, 1.0 if m.up > 0.0 else 0.0, delta * 7.0)
	var ground := 1.0 - _air
	var fall: float = m.fall * m.fall
	var room: Array = m.get("room", [9.0, 9.0])

	# hips: lower while walking, sinking as each foot takes the weight
	var bob := WALK_BOB * (0.5 + 0.5 * cos(2.0 * (m.phase - PI / 2.0) - 0.7))
	var run: float = m.run * _walk * ground
	var down := lerpf(0.5, RUN_DOWN, m.run)
	# lowest over the foot that is on the floor, highest in the leap between steps
	var leap := -RUN_BOB * cos(2.0 * (m.phase + PI / 2.0) - TAU * down)
	var easy: float = 1.0 - 0.75 * m.duck          # crouched, the knees already soak it up
	var drop: float = m.crouch * HIP + _walk * ground * easy * (WALK_DROP + bob * (1.0 - run)) + run * (RUN_DROP - leap)
	drop = minf(drop + Tuning.DUCK * m.duck, HIP - ANKLE - 1.0)
	_lean = move_toward(_lean, (-0.5 if m.back else 1.0) * RUN_LEAN * run + 0.1 * m.duck, delta * 1.6)
	var hip := lerpf(HIP - drop, 1.0, fall)
	_pelvis.position = Vector3(0, hip, fall * 0.5) / SIZE
	_pelvis.rotation = Vector3(fall * 1.4 + _lean, 0, 0)
	rotation.y = m.legs
	hull.rotation = Vector3(0, angle_difference(m.legs, m.hull), 0.02 * sin(m.phase) * _walk * ground)

	for i in 2:
		var part := fposmod(m.phase / TAU + 0.25 + (0.5 if i == 1 else 0.0), 1.0)
		# x = ahead of the hips, y = height of the ankle above the floor, z = toe down
		var at := _stand(i, m.duck).lerp(_step(part, down, m.run), _walk)
		at.y += STEP_LIFT * maxf(sin((part - 0.5) * TAU), 0.0) * _turn
		# in the air the feet hang from the hips: toes down going up, feet reaching for the floor coming down
		var up := Vector3(0.1 if i == 0 else -0.35, -2.12, 0.6 if i == 0 else 0.75)
		var fell := Vector3(0.45 if i == 0 else -0.1, -1.92, -0.08 if i == 0 else 0.2)
		var hang := fell.lerp(up, _rise)
		hang.y += hip
		at = at.lerp(hang, _air)
		at.y = maxf(at.y, _roll(0.0, at.z).y - m.above)      # never through the floor
		# next to cover it takes shorter steps, so that no foot goes into it
		at.x = clampf(at.x, minf(FOOT_BACK - room[1], 0.0), maxf(room[0] - FOOT_FRONT, 0.0))
		at = at.lerp(Vector3(-1.1, 0.75, 1.3), fall)      # knocked out: down on its knees
		_reach(i, at.x - fall * 0.5, at.y - hip, at.z, _pelvis.rotation.x)
		var swing := (1.0 if i == 0 else -1.0) * sin(m.phase) * lerpf(ARM_SWING, RUN_ARMS, m.run) * _walk * ground
		_arm[i].rotation.x = 0.2 + swing + 0.3 * _air * _rise - 0.6 * _air * (1.0 - _rise) + 0.35 * m.crouch - 0.9 * fall
		_forearm[i].rotation.x = -1.2 + 0.4 * swing + 0.4 * _air + 0.8 * fall
	_hold(fall)
	if fall == 0.0:
		_find_mounts(m.hull)
	_paint.albedo_color = _colour.lerp(Color.WHITE, m.glow)
	if _light:
		_light.set_shader_parameter("glow", m.glow)
		_blob.position.y = 0.05 - m.above      # stays on the floor while it jumps


## Where a foot is during the walk. For the first part (`down`: half, less at a sprint) it stands on the floor while the mech moves
## over it, rolling from heel to toe; for the rest it swings forward.
func _step(part: float, down: float, run: float) -> Vector3:
	var travel := PI / STRIDE
	if part < down:
		var s := part / down
		return _roll(STEP_FRONT - travel * s, _tilt(s))
	var u := (part - down) / (1.0 - down)
	var a := _roll(STEP_FRONT - travel, _tilt(1.0))
	var b := _roll(STEP_FRONT, _tilt(0.0))
	var at := a.lerp(b, u)
	# leaves and meets the floor already moving backwards with it, so the foot doesn't skid
	var hold := travel * 0.6
	at.x = _curve(a.x, b.x, -hold, u)
	at.y += (STEP_LIFT + RUN_LIFT * run) * sin(PI * u)
	at.z = lerpf(a.z, b.z, smoothstep(0.0, 0.8, u)) + 0.25 * run * sin(PI * u)
	return at


## Where a foot is standing still. Crouched, one foot is forward and the other back on its toes.
func _stand(i: int, duck: float) -> Vector3:
	var at := Vector3(0.12 if i == 0 else -0.12, ANKLE, 0.0)
	return at.lerp(_roll(0.6, 0.0) if i == 0 else _roll(-0.75, 0.55), duck)


func _tilt(s: float) -> float:
	return -0.25 * (1.0 - smoothstep(0.0, 0.18, s)) + 0.95 * smoothstep(0.45, 1.0, s)


## The ankle's place when the foot is tilted, keeping its heel or toe where it is on the floor.
func _roll(x: float, tilt: float) -> Vector3:
	var on := TOE if tilt > 0.0 else -HEEL
	return Vector3(x + on + ANKLE * sin(tilt) - on * cos(tilt), ANKLE * cos(tilt) + on * sin(tilt), tilt)


func _curve(a: float, b: float, slope: float, u: float) -> float:
	var v := u * u * u
	var w := u * u
	return a * (2.0 * v - 3.0 * w + 1.0) + b * (3.0 * w - 2.0 * v) + slope * (2.0 * v - 3.0 * w + u)


## Bend a leg so its ankle gets to a spot (measured from the hip) with the foot at an angle.
func _reach(i: int, ahead: float, height: float, tilt: float, lean: float) -> void:
	var far := Vector2(ahead, height).length()
	var knee := acos(clampf((far * far - THIGH * THIGH - SHIN * SHIN) / (2.0 * THIGH * SHIN), cos(KNEE_MAX), 1.0))
	var hip := atan2(-ahead, -height) - atan2(SHIN * sin(knee), THIGH + SHIN * cos(knee))
	_thigh[i].rotation = Vector3(hip - lean, 0, 0)
	_shin[i].rotation = Vector3(knee, 0, 0)
	foot[i].rotation = Vector3(tilt - hip - knee, 0, 0)


## Where each blaster and pod is now, after all the leaning and bobbing. `way` is where the hull looks, radians.
func _find_mounts(way: float) -> void:
	var back := Basis(Vector3.UP, way).inverse()
	for i in 2:
		if mounts[i]:
			spots[i] = back * (hull.global_transform * mounts[i].position - get_parent().global_position)


## Where they are on a mech standing still, before it has been drawn.
func _rest_mounts() -> void:
	for i in 2:
		var mirror := -1.0 if i == 0 else 1.0
		if sides[i] == Mech.BLASTER:
			spots[i] = gun_place * Vector3(mirror, 1, 1)
			reach[i] = barrel
		elif sides[i] == Mech.ROCKETS:
			spots[i] = Vector3(1.85 * mirror, 5.2, 0.7)
			reach[i] = POD_BARREL


## Turn the blaster or pod on a side to point at a spot in the world.
func point(i: int, to: Vector3) -> void:
	var what: Node3D = mounts[i]
	var d := hull.global_transform.orthonormalized().affine_inverse() * to - what.position * SIZE
	if d.length() > 0.1:
		what.rotation = Vector3(-atan2(d.y, Vector2(d.x, d.z).length()), atan2(d.x, d.z), 0)


## Show as many rockets in a side's pod as it has left. (The tablet's pod is one piece, so there it always looks full.)
func show_rockets(i: int, left_in_it: int) -> void:
	for k in _noses[i].size():
		if is_instance_valid(_noses[i][k]):
			_noses[i][k].visible = k < left_in_it


# ---------- the hammer fist and the plain fist ----------

const ARM_UP := Vector2(-2.4, -0.9)        # the upper arm and the forearm, radians: the hammer raised over the head
const ARM_DOWN := Vector2(-1.0, -0.25)     # and at the end of the blow, straight out in front
const FIST_BACK := Vector2(0.75, -2.3)     # a fist drawn back beside the body
const FIST_OUT := Vector2(-1.35, -0.2)     # and punched straight out

## The forearm becomes the handle: a piston rod runs on from the wrist to a heavy head with a steel face at each end.
## `wrist`: how far down the forearm the hand was, metres.
func _build_hammer(i: int, dark: Material, trim: Material, wrist: float, big := 1.0) -> void:
	var steel := _worn(Color("8b919c"))
	steel.metallic = 0.6
	var arm: Node3D = _forearm[i]
	_tube(arm, 0.27 * big, 0.34, Vector3(0, -wrist + 0.1, 0), dark, false)
	_tube(arm, 0.17 * big, 1.0, Vector3(0, -wrist - 0.4, 0), steel, false)
	for k in 3:
		_tube(arm, 0.22 * big, 0.08, Vector3(0, -wrist - 0.22 - k * 0.18, 0), dark, false)
	var hammer := Node3D.new()
	heads[i] = hammer
	hammer.name = "Hammer"
	hammer.position = Vector3(0, -wrist - 1.0, 0) / SIZE
	arm.add_child(hammer)
	_box(hammer, Vector3(0.95, 0.85, 1.25) * big, Vector3.ZERO, dark)
	for z in [-1.0, 1.0]:
		_box(hammer, Vector3(1.12, 1.02, 0.34) * big, Vector3(0, 0, z * 0.72 * big), steel)
		_box(hammer, Vector3(1.0, 0.9, 0.1) * big, Vector3(0, 0, z * 0.53 * big), trim)


## A hammer is carried cocked, its head above the waist, so that it clears the legs whichever way they turn.
var hold := Vector2(0.5, -2.4)             # the upper arm and the forearm, radians

func _hold(fall: float) -> void:
	for i in 2:
		if heads[i]:
			_arm[i].rotation.x = lerpf(hold.x, _arm[i].rotation.x, fall)
			_forearm[i].rotation.x = lerpf(hold.y, _forearm[i].rotation.x, fall)


var blows := [null, null]                  # other numbers for the next blow of a side (Tuning.melee), or null for its usual ones

func blow(i: int) -> Dictionary:
	return blows[i] if blows[i] != null else Tuning.melee(sides[i])


## The arm at the top of a swing and at the end of it: upper arm and forearm, radians.
func _swing_poses(i: int) -> Array:
	return [ARM_UP, ARM_DOWN] if sides[i] == Mech.HAMMER else [FIST_BACK, FIST_OUT]


var stops := [1.0, 1.0]                    # how far through the blow each arm got before it met something (0 to 1)

## Where the pieces of a side's hammer or fist are now, as measure() gives them: for mech.gd to see what a swing runs into.
func strike_print(i: int, hull_turn: float) -> Array:
	var head: Node3D = heads[i] if heads[i] else _forearm[i]
	return _prints_of(_hull_bits.filter(func(bit: Array) -> bool: return bit[0] == head or head.is_ancestor_of(bit[0])), hull_turn)


## The middle of a side's hammer head, or of its fist.
func strike_at(i: int) -> Vector3:
	return heads[i].global_position if heads[i] else _forearm[i].global_transform * Vector3(0, -1.1 / SIZE, 0)


## Move a side's arm for a swing that started `t` seconds ago (less than 0: no swing). Call it after pose.
func swing_arm(i: int, t: float) -> void:
	if t < 0.0 or not Mech.strikes(sides[i]):
		stops[i] = 1.0
		return
	var m := blow(i)
	var up: Vector2 = _swing_poses(i)[0]
	var down: Vector2 = _swing_poses(i)[1]
	var rest := Vector2(_arm[i].rotation.x, _forearm[i].rotation.x)
	var to: Vector2
	if t < m.windup:
		to = rest.lerp(up, 1.0 - pow(1.0 - t / m.windup, 2.0))
	elif t < m.windup + m.strike:
		to = up.lerp(down, minf(pow((t - m.windup) / m.strike, 2.0), stops[i]))
	else:
		to = up.lerp(down, stops[i]).lerp(rest, smoothstep(0.15, 1.0, (t - m.windup - m.strike) / m.rest))
	_arm[i].rotation.x = to.x
	_forearm[i].rotation.x = to.y


# ---------- the rocket pod in place of an arm ----------

## The arm comes off at the shoulder. A capped mount takes its place, and the pod turns on a post above it,
## as the blaster does on the other shoulder. It is kept narrow: no wider than the arm it replaces.
## (The model looks along +Z and its left is +X.)
func _build_pod(i: int, dark: Material, trim: Material) -> void:
	_arm[i].visible = false
	var joint: Vector3 = _arm[i].position * SIZE
	var out := 0.05 if i == 0 else -0.05
	# the mount doesn't move, so it is part of the hull
	_box(hull, Vector3(0.5, 0.7, 0.7), joint + Vector3(out, 0, 0), dark)
	_box(hull, Vector3(0.62, 0.34, 0.84), joint + Vector3(out, 0.3, 0), _paint)
	_box(hull, Vector3(0.66, 0.1, 0.88), joint + Vector3(out, 0.1, 0), trim)
	_tube(hull, 0.2, POD_UP.y - 0.75, joint + Vector3(out, (POD_UP.y - 0.25) / 2.0, 0), dark, false)
	var pod := Node3D.new()
	mounts[i] = pod
	pod.name = "Pod"
	pod.position = (joint + Vector3(out, POD_UP.y, 0)) / SIZE
	hull.add_child(pod)
	var red := _worn(Color("c8402a"))
	_box(pod, Vector3(1.0, 0.96, 1.4), Vector3(0, 0, 0.1), _paint)
	_box(pod, Vector3(1.04, 1.0, 0.18), Vector3(0, 0, 0.45), trim)
	_box(pod, Vector3(0.7, 0.5, 0.25), Vector3(0, 0, -0.7), dark)
	for x in [-0.24, 0.24]:
		for y in [-0.23, 0.23]:
			_tube(pod, 0.19, 0.14, Vector3(x, y, POD_BARREL - 0.07), dark)
			_noses[i].append(_tube(pod, 0.14, 0.3, Vector3(x, y, POD_BARREL + 0.05), red, true, 0.02))


func _build_gun(i: int, dark: Material, trim: Material) -> void:
	var steel := _worn(Color("8b919c"))
	steel.metallic = 0.6
	# the gun turns about the middle of its barrel, exactly where mech.gd says shots start
	var at := Vector3(Mech.GUN_PIVOT.x * (1.0 if i == 0 else -1.0), Mech.GUN_PIVOT.y - HIP - hull.position.y * SIZE, -Mech.GUN_PIVOT.z)
	var post := Node3D.new()
	post.position = at / SIZE
	hull.add_child(post)
	_tube(post, 0.17, GUN_POST, Vector3(0, -GUN_POST / 2.0 - 0.1, 0), dark, false)
	var gun := Node3D.new()
	mounts[i] = gun
	gun.position = post.position
	hull.add_child(gun)
	_box(gun, Vector3(0.5, 0.48, 1.15), Vector3(0, 0, 0.05), _paint)
	_box(gun, Vector3(0.53, 0.14, 0.42), Vector3(0, 0.2, -0.2), trim)
	_tube(gun, 0.13, 1.1, Vector3(0, 0, 1.12), dark)
	_tube(gun, 0.19, 0.28, Vector3(0, 0, Mech.BARREL - 0.14), steel)
	for k in 3:
		_tube(gun, 0.17, 0.06, Vector3(0, 0, 0.82 + k * 0.2), steel)


# sizes and places in metres, like everything else here
func _box(to: Node3D, size: Vector3, at: Vector3, look: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size / SIZE
	_add(to, mesh, at, look)


## `tip`: the radius of its front end, for a cone (left out, it is a plain tube).
func _tube(to: Node3D, radius: float, length: float, at: Vector3, look: Material, forward := true, tip := -1.0) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = (radius if tip < 0.0 else tip) / SIZE
	mesh.bottom_radius = radius / SIZE
	mesh.height = length / SIZE
	mesh.radial_segments = 24
	mesh.rings = 0
	var i := _add(to, mesh, at, look)
	if forward:
		i.rotation.x = PI / 2.0
	return i


func _add(to: Node3D, mesh: Mesh, at: Vector3, look: Material) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	i.mesh = mesh
	i.position = at / SIZE
	i.material_override = look
	to.add_child(i)
	return i


## Paint with faint patches of wear, so big flat plates don't look like plastic.
func _worn(c: Color) -> StandardMaterial3D:
	if not _wear:
		_wear = NoiseTexture2D.new()
		_wear.seamless = true
		_wear.generate_mipmaps = true
		_wear.noise = FastNoiseLite.new()
		_wear.noise.frequency = 0.02
		_wear.noise.fractal_octaves = 6
		_wear.color_ramp = Gradient.new()
		_wear.color_ramp.colors = PackedColorArray([Color.WHITE, Color(0.95, 0.94, 0.92), Color(0.82, 0.8, 0.78)])
		_wear.color_ramp.offsets = PackedFloat32Array([0.3, 0.6, 0.8])
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.albedo_texture = _wear
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * 14.0
	m.roughness = 0.5
	m.metallic = 0.3
	return m
