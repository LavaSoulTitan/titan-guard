class_name TankerModel
extends MechModel
## What Tanker looks like and how it moves: the designer's mech on two triangular tank tracks instead of legs.
## Looks only, like MechModel: speed, jumps and shots are decided in mech.gd (which asks solids() what else stops a shot).
##
## The body (models/tanker.glb) is made from the printable model by tools/make_tanker.py. The treads are made
## here: each link is moved round its track by exactly as far as the mech drove, so a link on the floor never slides,
## and the two tracks run at different speeds when it turns. The `legs` direction of mech.gd is the way the tracks point.

const TANKER := preload("res://models/tanker.glb")
const GUN := Vector3(0.45, 5.0, 0.09)   # where the blaster turns: x = right, y = up, z = back
const GUN_BARREL := 1.16                # from there to the front of the blaster
const HALF := 1.2855                    # from the middle of the mech to the middle of a track
const TRACK_FLOOR := Vector2(0.4, 1.9)  # half the floor one track covers: across and along
## The loop a track runs round, seen from the side: how far back, how high and how big (to the outside of the
## tread plates) each of its three end wheels is. Front, rear, drive wheel on top.
const LOOP := [Vector3(-1.5, 0.45, 0.402), Vector3(1.5, 0.45, 0.402), Vector3(0.15, 1.992, 0.462)]
const LINKS := 46                       # tread plates on one track
const PLATE := 0.066                    # how thick a plate is
const WHEELS := {"Front": 0.336, "Rear": 0.336, "Top": 0.396, "A": 0.23, "B": 0.23, "C": 0.23}   # radius, metres
const CLATTER := 0.8                    # metres driven between two clanks of the treads (five links)
# Crouching: the tracks slide apart and the hull sits down between them.
const SPREAD := 0.9                     # how far out each track slides
const SIT := 0.97                       # how far down the hull comes
# Jumping: the tracks tip nose-down about their top wheels, so their fronts stay on the floor and push it away.
const KICK := 0.5                       # radians, the furthest they tip
const LEVEL := 3.0                      # radians a second they come level again on the way down
const BEND := 0.2                       # standing, the hull can only sink this far before it meets the tracks

var _track: Array = []                 # left, right
var _track_at: Array = []
var _tread: Array = []                 # the links of each track, drawn as one thing
var _link_at := [PackedVector3Array(), PackedVector3Array()]      # where each link is on its track (for the tests)
var _wheels: Array = []                # [node, radius] for each track
var _belt := [0.0, 0.0]                # how far each track has run, metres
var _hull_at := Vector3.ZERO
var _path := PackedVector3Array()      # round the loop: x = back, y = up, z = the angle it faces
var _run_to := PackedFloat32Array()    # how far round the loop each of those points is
var _was_at := Vector3.ZERO
var _was_legs := 0.0
var _beams: Array = []                 # what holds the two beams of each track: it slides with the track but never tips
var _kick := 0.0                       # how far the tracks are tipped nose-down, radians
var _out := 0.0                        # how far the tracks have slid apart, metres
var _placed := false                   # false until it has been drawn once where it now stands


func reset() -> void:
	_rest_mounts()
	_out = 0.0
	_kick = 0.0
	_lean = 0.0
	_air = 0.0
	_placed = false


func gait(_how_fast: float) -> float:
	return PI / CLATTER


func setup(colour: Color) -> void:
	_colour = colour
	barrel = GUN_BARREL
	step_sound = "track"
	gun_place = GUN
	var body := TANKER.instantiate()
	body.scale = Vector3.ONE * SIZE
	body.rotation.y = PI            # the model looks along +Z, the game along -Z
	add_child(body)
	hull = body.find_child("Hull")
	# the blaster it was drawn with is the right side's; one on the left is the same again, mirrored
	var blaster: Node3D = body.find_child("Blaster")
	if sides[0] == Mech.BLASTER:
		mounts[0] = blaster.duplicate()
		mounts[0].position.x = -blaster.position.x
		blaster.get_parent().add_child(mounts[0])
	if sides[1] == Mech.BLASTER:
		mounts[1] = blaster
	else:
		blaster.visible = false
	_hull_at = hull.position
	_paint = _worn(colour)
	var dark := _worn(Color("33363c"))
	var steel := _worn(Color("6c727c"))
	steel.metallic = 0.6
	var rubber := StandardMaterial3D.new()
	rubber.albedo_color = Color("24262a")
	rubber.roughness = 0.9
	var lens := StandardMaterial3D.new()
	lens.albedo_color = Color("bfeaf5")
	lens.emission_enabled = true
	lens.emission = Color("9fd8ea")
	lens.emission_energy_multiplier = 0.6
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color("141b28")
	glass.roughness = 0.15
	glass.metallic = 0.4
	var looks := {"Paint": _paint, "Dark": dark, "Bone": _worn(Color("d8c79b")), "Steel": steel, "Track": rubber, "Lens": lens, "Glass": glass}
	for m: MeshInstance3D in body.find_children("*", "MeshInstance3D"):
		for i in m.mesh.get_surface_count():
			var look: String = m.mesh.surface_get_material(i).resource_name
			if looks.has(look):
				m.set_surface_override_material(i, looks[look])
	_lay_loop()
	var link := _link(rubber)
	for side in ["Left", "Right"]:
		_arm.append(body.find_child("UpperArm" + side))
		_forearm.append(body.find_child("Forearm" + side))
		var t: Node3D = body.find_child("Track" + side)
		_track.append(t)
		_track_at.append(t.position)
		var turning := []
		for w in WHEELS:
			turning.append([body.find_child("Wheel" + w + side), WHEELS[w]])
		_wheels.append(turning)
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = link
		many.instance_count = LINKS
		var treads := MultiMeshInstance3D.new()
		treads.multimesh = many
		treads.scale = Vector3.ONE / SIZE      # the links are made full size
		t.add_child(treads)
		_tread.append(treads)
		# two beams that hold the track when it slides out; inside the chassis until then
		var hold := Node3D.new()
		hold.name = "Beams" + side
		hold.position = t.position
		t.get_parent().add_child(hold)
		_beams.append(hold)
		var inward := 1.0 if side == "Right" else -1.0
		for z in [-0.6, 0.6]:
			_box(hold, Vector3(1.1, 0.34, 0.34), Vector3(inward * 1.145, 1.15, z), dark)
	for i in 2:
		match sides[i]:
			Mech.ROCKETS: _build_pod(i, dark, looks.Bone)
			Mech.HAMMER: _build_hammer(i, dark, looks.Bone, 1.55, 1.15)
	_rest_mounts()
	_place_links()
	_note_pieces(body, false)       # its tracks have footprints of their own
	if Tablet.on:
		_light = Tablet.lighten(self, _paint)
		_blob = Tablet.blob()
		add_child(_blob)


## Put every piece in its place. See MechModel.pose for what `m` holds; `legs` is the way the tracks point.
func pose(delta: float, m: Dictionary) -> void:
	_air = move_toward(_air, 0.0 if m.on_floor else 1.0, delta * 8.0)
	_rise = move_toward(_rise, 1.0 if m.up > 0.0 else 0.0, delta * 7.0)
	var fall: float = m.fall * m.fall
	rotation.y = m.legs

	# crouching: first the tracks slide out, then the hull sits down between them
	var out: float = SPREAD * smoothstep(0.0, 0.55, m.duck)
	_out = out
	var sit: float = SIT * smoothstep(0.3, 1.0, m.duck)
	# a jump or a landing: the hull sinks a little on its waist (less when it is already sitting)
	var bend := clampf(m.crouch * 0.6 + 0.15 * fall, -0.04, BEND) * (1.0 - smoothstep(0.0, 0.5, m.duck))
	# a jump: on the way up the fronts of the tracks stay on the floor for as long as they can reach it, then
	# stay down; on the way down the tracks come level, and they never dip under the floor it took off from
	var reach := _tip_for(m.above)
	if not m.on_floor and m.up > 0.0 and not m.get("dodge", false):
		_kick = maxf(_kick, reach)
	else:
		_kick = minf(move_toward(_kick, 0.0, delta * LEVEL), reach) if not m.on_floor else move_toward(_kick, 0.0, delta * LEVEL * 4.0)
	var tip := Basis(Vector3.RIGHT, _kick)
	var axle := Vector3(0, LOOP[2].y, -LOOP[2].x) / SIZE      # the model looks along +Z
	for i in 2:
		var slid: Vector3 = _track_at[i] + Vector3((out if i == 0 else -out) / SIZE, 0, 0)
		_track[i].transform = Transform3D(tip, slid + axle - tip * axle)
		_beams[i].position = slid

	# the tracks run as far as the mech drove along them; turning, the outer one runs further
	if _placed:
		var along := (global_position - _was_at).dot(Basis(Vector3.UP, m.legs) * Vector3.FORWARD)
		var turn := angle_difference(_was_legs, m.legs) * (HALF + out)
		for i in 2:
			var go := along + (turn if i == 1 else -turn)
			_belt[i] = fposmod(_belt[i] + go, _run_to[_run_to.size() - 1])
			for w in _wheels[i]:
				w[0].rotation.x += go / w[1]
		_place_links()
	_was_at = global_position
	_was_legs = m.legs
	_placed = true

	_lean = move_toward(_lean, (-0.5 if m.back else 1.0) * 0.08 * m.run, delta * 1.6)
	hull.position = _hull_at - Vector3(0, sit + bend, 0) / SIZE
	hull.rotation = Vector3(_lean + 0.3 * fall, angle_difference(m.legs, m.hull), 0)
	for i in 2:
		# claws up a little in the air, hanging when it is knocked out
		_arm[i].rotation.x = 0.21 - 0.3 * _air * _rise - 0.12 * m.run + 0.03 * fall
		_forearm[i].rotation.x = -1.71 + 0.2 * _air * (1.0 - _rise) + 0.26 * fall
	_hold(fall)
	if fall == 0.0:
		_find_mounts(m.hull)
	else:
		for i in 2:
			if sides[i] == Mech.BLASTER:
				mounts[i].rotation.x = lerpf(mounts[i].rotation.x, 0.45, fall)      # the blaster droops
	_paint.albedo_color = _colour.lerp(Color.WHITE, m.glow)
	if _light:
		_light.set_shader_parameter("glow", m.glow)
		_blob.position.y = 0.05 - m.above      # stays on the floor while it jumps


## The two tracks stop shots, wherever they point and however far apart they are: a block the shape of each.
func solids() -> Array:
	var block := PackedVector3Array()
	for i in range(0, _path.size() - 1, 4):
		for x in [-0.42, 0.42]:
			block.append(Vector3(x, _path[i].y, _path[i].x))
	return [block, block]


## The floor under each track: it reaches further than the round body, and further still when they slide out.
## A hair narrower than the tracks, so that driving along a wall it is the body that touches.
func footprints(duck: float) -> Array:
	var out := SPREAD * smoothstep(0.0, 0.55, duck)
	return [[Vector2(-HALF - out, 0), TRACK_FLOOR, 0.0], [Vector2(HALF + out, 0), TRACK_FLOOR, 0.0]]


func solid_at(i: int) -> Transform3D:
	var tip := Basis(Vector3.RIGHT, -_kick)
	var axle := Vector3(0, LOOP[2].y, LOOP[2].x)
	return global_transform * Transform3D(tip, Vector3((HALF + _out) * (-1.0 if i == 0 else 1.0), 0, 0) + axle - tip * axle)


## How far the tracks must tip, about their top wheels, for their front wheels to reach the floor from this high
## (0 on the floor, KICK at most).
func _tip_for(above: float) -> float:
	var ahead: float = LOOP[2].x - LOOP[0].x
	var down: float = LOOP[2].y - LOOP[0].y
	var far := Vector2(ahead, down).length()
	if above <= 0.0:
		return 0.0
	return clampf(atan2(ahead, down) - acos(minf((down + above) / far, 1.0)), 0.0, KICK)


## Where a tread link is in the world: the middle of the outside of its plate. For the tests.
func link_at(side: int, i: int) -> Vector3:
	return _tread[side].global_transform * _link_at[side][i]


# ---------- the treads ----------

## Work out the loop once: round each end wheel, with straight runs between. It starts under the front
## wheel and goes back along the floor, so a link's place in it grows as the mech drives forward.
func _lay_loop() -> void:
	var faces := []                    # the way each straight run faces
	for i in 3:
		var a: Vector3 = LOOP[i]
		var b: Vector3 = LOOP[(i + 1) % 3]
		var d := Vector2(b.x - a.x, b.y - a.y)
		var c := (a.z - b.z) / d.length()
		d = d.normalized()
		var s := sqrt(1.0 - c * c)
		faces.append(Vector2(d.x * c + d.y * s, d.y * c - d.x * s))
	for i in 3:
		var from: float = faces[(i + 2) % 3].angle()
		var sweep := fposmod(faces[i].angle() - from, TAU)
		for k in 25:
			var a := from + sweep * k / 24.0
			_path.append(Vector3(LOOP[i].x + LOOP[i].z * cos(a), LOOP[i].y + LOOP[i].z * sin(a), a))
	_path.append(_path[0])
	_run_to.append(0.0)
	for i in range(1, _path.size()):
		_run_to.append(_run_to[i - 1] + Vector2(_path[i].x - _path[i - 1].x, _path[i].y - _path[i - 1].y).length())


## One tread plate with its two grips and the guide tooth that runs between the wheels.
## x = across the track, y = outwards, z = the way the track runs.
func _link(look: Material) -> Mesh:
	var pitch := _run_to[_run_to.size() - 1] / LINKS
	var m := MeshMaker.new()
	m.box(Vector3(0.84, PLATE, pitch * 0.94), Vector3(0, -PLATE / 2.0, 0), Color.WHITE)
	m.box(Vector3(0.39, 0.084, 0.135), Vector3(0.225, 0.006, pitch * 0.25), Color.WHITE)
	m.box(Vector3(0.39, 0.084, 0.135), Vector3(-0.225, 0.006, -pitch * 0.25), Color.WHITE)
	m.box(Vector3(0.09, 0.09, 0.08), Vector3(0, -0.093, 0), Color.WHITE)
	return m.done(look)


func _place_links() -> void:
	var length := _run_to[_run_to.size() - 1]
	for side in 2:
		var many: MultiMesh = _tread[side].multimesh
		_link_at[side].resize(LINKS)
		for i in LINKS:
			var far := fposmod(_belt[side] + i * length / LINKS, length)
			var k := clampi(_run_to.bsearch(far, false) - 1, 0, _path.size() - 2)
			var part := (far - _run_to[k]) / maxf(_run_to[k + 1] - _run_to[k], 0.0001)
			var p := _path[k].lerp(_path[k + 1], part)
			var a := lerp_angle(_path[k].z, _path[k + 1].z, part)
			# the model looks along +Z, so "back" is -Z
			var facing := Vector3(0, sin(a), -cos(a))
			many.set_instance_transform(i, Transform3D(Basis(Vector3.RIGHT, facing, Vector3.RIGHT.cross(facing)), Vector3(0, p.y, -p.x)))
			_link_at[side][i] = Vector3(0, p.y, -p.x)
