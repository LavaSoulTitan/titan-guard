class_name FoeModel
extends MechModel
## The opponents in a challenge: Scrapper, Gunner, Bruiser and the boss WRECKER-01. Each is built here from simple solid
## shapes, after the designer's pictures in Mech Brawler. Looks only, like MechModel.
##
## They are made at their real size in metres, looking along +Z with their left at +X. Each has a hull that turns at the
## waist, two or four legs that step where it walks, and arms or a gun. Everything on one joint is joined into one mesh,
## and the meshes are made once and shared.

const SCRAPPER := "SCRAPPER"
const GUNNER := "GUNNER"
const BRUISER := "BRUISER"
const WRECKER := "WRECKER-01"

## What mech.gd needs to know about each, as Mech.KINDS has for the players' mechs.
##   radius, tall: the column that shots hit and cover stops      chest: the height others aim at
##   legs_top: its legs are no taller than this      far: no part of it is further than this from its middle
##   eyes: where it looks from and, for the gunner, where the gun turns     sides: what its left and right side carry
const ROWS := {
	SCRAPPER: {"name": "SCRAPPER", "radius": 0.9, "tall": 2.5, "chest": 1.5, "legs_top": 1.3, "far": 3.2, "eyes": Vector3(0, 2.0, -0.6), "sides": [Mech.NOTHING, Mech.CLAW]},
	GUNNER: {"name": "GUNNER", "radius": 1.05, "tall": 3.2, "chest": 1.9, "legs_top": 1.9, "far": 3.2, "eyes": Vector3(0, 2.72, 0), "sides": [Mech.NOTHING, Mech.BLASTER]},
	BRUISER: {"name": "BRUISER", "radius": 1.5, "tall": 4.5, "chest": 2.9, "legs_top": 2.1, "far": 3.6, "eyes": Vector3(0, 3.5, -1.2), "sides": [Mech.NOTHING, Mech.SLAM]},
	WRECKER: {"name": "WRECKER-01", "radius": 2.4, "tall": 8.6, "chest": 5.6, "legs_top": 3.9, "far": 6.2, "eyes": Vector3(0, 7.2, -1.4), "sides": [Mech.ROCKETS, Mech.BOOSTER]},
}
const WARN := Color("ff8a2a")      # it glows towards this before it attacks

const GLOW := 0.9                  # how brightly its eyes and lamps shine

static var _made := {}             # the name of a joint -> [its mesh, which surfaces wear the mech's own paint]

var who := SCRAPPER                # a row of ROWS; set it before setup
var warn := 0.0                    # 0 to 1: about to attack. foe_brain.gd fades it in and out slowly, so it never flashes
var _body: Node3D
var _legs_of: Array = []           # {root, thigh, shin, foot, a, b, knee, ankle, home, phase}
var _pace := 0.8                   # metres a foot travels while it is on the floor
var _raise := 0.3
var _waist := Vector3.ZERO         # where the hull turns
var _hips := 1.0
var _rest_arm := [Vector2.ZERO, Vector2.ZERO]
var _swings := [ARM_UP, ARM_DOWN]
const RAM_HOLD := Vector2(-0.5, -2.1)       # the ram: the hammer up in front of the shoulder, its motors burning behind it
var _sink := 0.5                   # how far the hull comes down when it is knocked out
var _glow: StandardMaterial3D
var _jets: Array = []              # the flames of the booster hammer
var _stuff := {}                   # the materials by name
var _parts_of := {}                # while building: joint -> {material: SurfaceTool}
var _solid_bits: Array = []        # [piece, its corners]: what shots can hit outside the column


func setup(colour: Color) -> void:
	_colour = colour
	barrel = 1.95
	gun_place = ROWS[who].eyes
	_body = Node3D.new()
	_body.scale = Vector3.ONE * SIZE
	_body.rotation.y = PI
	add_child(_body)
	_paint = _grit(colour)
	_glow = StandardMaterial3D.new()
	_glow.albedo_color = Color("ffb02e") if who == WRECKER else Color("b04dff")
	_glow.emission_enabled = true
	_glow.emission = Color("ff8a14") if who == WRECKER else Color("8a2be2")
	_glow.emission_energy_multiplier = GLOW
	_glow.roughness = 0.2
	var steel := _worn(Color("7d838d"))
	steel.metallic = 0.7
	steel.uv1_scale = Vector3.ONE * 7.0
	_stuff = {"paint": _paint, "dark": _grit(Color("24222b")), "bone": _worn(Color("d9d2bd")), "steel": steel, "glow": _glow,
		"trim": _grit(Color("d9822b")), "deep": _grit(colour.darkened(0.55)), "red": _grit(Color("c8402a"))}
	match who:
		SCRAPPER: _scrapper()
		GUNNER: _gunner()
		BRUISER: _bruiser()
		WRECKER: _wrecker()
	_finish()
	_rest_mounts()
	_note_pieces(_body)
	for bit in _hull_bits:
		_solid_bits.append(bit)
	if Tablet.on:
		_light = Tablet.lighten(self, _paint)
		_blob = Tablet.blob()
		_blob.scale = Vector3.ONE * ROWS[who].radius / 1.6
		add_child(_blob)


# ---------- the four of them ----------

## A hunched crawler: a bone crest from its snout back over its tail, ribs, purple crystals and claws.
func _scrapper() -> void:
	_waist = Vector3(0, 1.3, -0.3)
	_hips = 1.3
	_pace = 1.0
	_raise = 0.35
	hull = _joint("Hull", _body, _waist)
	_ribs(hull, Vector3(0, -0.05, -0.35), Vector3(0, 0.3, 0.85), 0.34, 0.5, 9)
	_rod(hull, "dark", Vector3(0, 0.3, 0.8), Vector3(0, 0.62, 1.15), 0.34, 0.22)
	var tail := _joint("Tail", hull, Vector3(0, -0.05, -0.35))
	_ribs(tail, Vector3.ZERO, Vector3(0, -0.75, -1.0), 0.32, 0.07, 8)
	for k in 5:
		var at := Vector3(0, 0.3 + 0.09 * k, -0.5 + k * 0.28)
		_spike(hull, "glow", at, at + Vector3(0, 0.34 + 0.1 * (k % 3), -0.18), 0.1)
		_spike(hull, "glow", at + Vector3(0.14, -0.05, 0.1), at + Vector3(0.24, 0.2, 0.0), 0.06)
	var head := _joint("Head", hull, Vector3(0, 0.66, 1.05))
	_ball(head, "bone", Vector3(0, 0.02, 0.3), Vector3(0.3, 0.27, 0.48))
	_rod(head, "bone", Vector3(0, -0.06, 0.55), Vector3(0, -0.2, 0.85), 0.2, 0.13)
	for s in [-1.0, 1.0]:
		_ball(head, "dark", Vector3(s * 0.22, 0.03, 0.44), Vector3(0.12, 0.15, 0.17))
		_ball(head, "glow", Vector3(s * 0.25, 0.03, 0.47), Vector3(0.1, 0.12, 0.13))
		for k in 4:
			_rod(head, "steel", Vector3(s * 0.1, -0.22, 0.5 + k * 0.1), Vector3(s * 0.1, -0.44, 0.52 + k * 0.1), 0.025, 0.008)
	# the crest: bone plates from the brow, up and back, and down to a point
	var crest := _joint("Crest", head, Vector3.ZERO)
	var last := Vector3(0, 0.12, 0.3)
	for k in 8:
		var t := (k + 1) / 8.0
		var next := Vector3(0, 0.12 + 0.36 * sin(t * PI * 0.72) - 0.5 * t * t * t, 0.3 - 2.1 * t)
		_rod(crest, "bone", last, next.lerp(last, 0.04), lerpf(0.26, 0.05, k / 8.0), lerpf(0.26, 0.04, t))
		_ball(crest, "deep", next, Vector3.ONE * lerpf(0.24, 0.04, t))
		last = next
	for i in 2:
		var s := 1.0 if i == 0 else -1.0
		var arm := _joint("Arm%d" % i, hull, Vector3(s * 0.52, 0.22, 0.62))
		_ball(arm, "bone", Vector3.ZERO, Vector3.ONE * 0.19)
		_rod(arm, "bone", Vector3.ZERO, Vector3(0, -0.6, 0), 0.085, 0.07)
		var fore := _joint("Fore%d" % i, arm, Vector3(0, -0.62, 0))
		_ball(fore, "bone", Vector3.ZERO, Vector3.ONE * 0.13)
		for k in 5:
			_rod(fore, "bone", Vector3(0, -k * 0.14, 0), Vector3(0, -k * 0.14 - 0.12, 0), 0.085, 0.07)
		_ball(fore, "dark", Vector3(0, -0.74, 0), Vector3(0.12, 0.13, 0.09))
		for k in 3:
			_spike(fore, "steel", Vector3((k - 1) * 0.08, -0.78, 0.02), Vector3((k - 1) * 0.15, -1.12, 0.14), 0.045)
		_arm.append(arm)
		_forearm.append(fore)
	_rest_arm = [Vector2(-0.25, -0.35), Vector2(-0.25, -0.35)]
	_swings = [Vector2(-2.7, -0.7), Vector2(-0.95, -0.1)]
	for i in 2:
		_leg(i, Vector3(0.42 if i == 0 else -0.42, 1.3, -0.5), 0.72, 0.7, 0.14, 1.0, PI * i, {"up": "dark", "r": 0.13, "joint": "bone", "toes": "steel"})


## A cannon on four legs.
func _gunner() -> void:
	_waist = Vector3(0, 1.85, 0)
	_hips = 1.7
	_pace = 0.9
	_raise = 0.28
	hull = _joint("Hull", _body, _waist)
	_ball(hull, "deep", Vector3(0, -0.2, 0), Vector3(0.55, 0.36, 0.62))
	_rod(hull, "dark", Vector3(0, -0.05, 0), Vector3(0, 0.3, 0), 0.5, 0.46)
	for s in [-1.0, 1.0]:
		_box_on(hull, "steel", Vector3(0.14, 0.62, 0.5), Vector3(s * 0.55, 0.52, 0))
		_rod(hull, "dark", Vector3(s * 0.46, 0.87, 0), Vector3(s * 0.68, 0.87, 0), 0.2, 0.2)
		_ball(hull, "glow", Vector3(s * 0.38, -0.16, 0.44), Vector3.ONE * 0.09)
	# the cannon turns up and down on its own; its middle is where the eyes are
	var gun := _joint("Cannon", hull, Vector3(0, 0.87, 0))
	mounts[1] = gun
	_rod(gun, "paint", Vector3(0, 0, -0.95), Vector3(0, 0, 0.55), 0.44, 0.44)
	for z in [-0.95, -0.3, 0.2, 0.55]:
		_rod(gun, "deep", Vector3(0, 0, z - 0.07), Vector3(0, 0, z + 0.07), 0.49, 0.49)
	_rod(gun, "steel", Vector3(0, 0, -1.3), Vector3(0, 0, -1.0), 0.34, 0.34)
	_rod(gun, "deep", Vector3(0, 0, -1.45), Vector3(0, 0, -1.3), 0.44, 0.44)
	_rod(gun, "steel", Vector3(0, 0, 0.6), Vector3(0, 0, 1.75), 0.33, 0.24)
	_rod(gun, "dark", Vector3(0, 0, 1.68), Vector3(0, 0, 1.95), 0.3, 0.3)
	_rod(gun, "glow", Vector3(0, 0, 1.9), Vector3(0, 0, 1.97), 0.22, 0.22)
	for s in [-1.0, 1.0]:
		_rod(gun, "steel", Vector3(s * 0.07, 0.4, -0.45), Vector3(s * 0.07, 0.74, -0.35), 0.03, 0.03)
	for i in 4:
		var side := 1.0 if i % 2 == 0 else -1.0
		var front := 1.0 if i < 2 else -1.0
		_leg(i, Vector3(side * 0.5, 1.7, front * 0.42), 0.85, 0.9, 0.16, front, PI * ((i % 2) ^ (i / 2)), {"up": "paint", "r": 0.19, "joint": "steel", "toes": "steel", "splay": side * 0.2, "home": front * 0.3})


## A hulking brute with a row of spikes down its back and arms that reach the floor.
func _bruiser() -> void:
	_waist = Vector3(0, 2.0, -0.35)
	_hips = 2.0
	_pace = 1.35
	_raise = 0.35
	_sink = 0.9
	hull = _joint("Hull", _body, _waist)
	_ball(hull, "paint", Vector3(0, 0.0, 0), Vector3(0.62, 0.48, 0.52))
	_ribs(hull, Vector3(0, 0.15, 0), Vector3(0, 0.95, 0.4), 0.52, 0.72, 6)
	_ball(hull, "deep", Vector3(0, 1.3, 0.5), Vector3(0.98, 0.72, 0.78))
	for s in [-1.0, 1.0]:
		_ball(hull, "paint", Vector3(s * 0.42, 1.25, 0.86), Vector3(0.5, 0.42, 0.42))
		for k in 4:
			_rod(hull, "paint", Vector3(s * 0.16, 0.95 - k * 0.2, 1.0 - k * 0.16), Vector3(s * 0.72, 1.0 - k * 0.2, 0.55 - k * 0.12), 0.075, 0.06)
	# spine and its spikes
	for k in 10:
		var t := k / 9.0
		var at := Vector3(0, lerpf(0.5, 1.95, sin(t * PI * 0.5)), lerpf(-0.55, 1.15, t))
		_ball(hull, "paint", at - Vector3(0, 0.12, 0), Vector3(0.34, 0.22, 0.2))
		_spike(hull, "glow", at, at + Vector3(0, 0.42 + 0.3 * sin(t * PI), -0.3 + 0.35 * t), 0.11)
	var head := _joint("Head", hull, Vector3(0, 1.5, 1.25))
	_ball(head, "paint", Vector3(0, 0.05, 0.28), Vector3(0.33, 0.32, 0.46))
	_ball(head, "dark", Vector3(0, -0.17, 0.42), Vector3(0.25, 0.17, 0.32))
	_rod(head, "paint", Vector3(0, -0.36, 0.1), Vector3(0, -0.34, 0.66), 0.17, 0.12)
	for s in [-1.0, 1.0]:
		_ball(head, "glow", Vector3(s * 0.18, 0.08, 0.64), Vector3(0.09, 0.05, 0.07))
		for k in 4:
			_spike(head, "bone", Vector3(s * (0.05 + k * 0.05), -0.05, 0.72 - k * 0.06), Vector3(s * (0.05 + k * 0.05), -0.2, 0.72 - k * 0.06), 0.03)
			_spike(head, "bone", Vector3(s * (0.05 + k * 0.05), -0.3, 0.7 - k * 0.07), Vector3(s * (0.05 + k * 0.05), -0.17, 0.71 - k * 0.07), 0.03)
	for i in 2:
		var s := 1.0 if i == 0 else -1.0
		var arm := _joint("Arm%d" % i, hull, Vector3(s * 1.2, 1.45, 0.45))
		_ball(arm, "paint", Vector3(s * 0.05, 0.05, 0), Vector3(0.52, 0.58, 0.6))
		_ball(arm, "deep", Vector3(s * 0.16, 0.05, 0), Vector3(0.46, 0.4, 0.42))
		_ball(arm, "paint", Vector3(0, -0.62, 0), Vector3(0.28, 0.55, 0.3))
		var fore := _joint("Fore%d" % i, arm, Vector3(0, -1.15, 0))
		_ball(fore, "steel", Vector3.ZERO, Vector3.ONE * 0.24)
		_ball(fore, "paint", Vector3(0, -0.5, 0), Vector3(0.34, 0.62, 0.36))
		for k in 3:
			_rod(fore, "deep", Vector3(0, -0.3 - k * 0.24, 0), Vector3(0, -0.36 - k * 0.24, 0), 0.36 - k * 0.02, 0.36 - k * 0.02)
		_box_on(fore, "paint", Vector3(0.5, 0.42, 0.4), Vector3(0, -1.15, 0))
		for k in 4:
			var x := (k - 1.5) * 0.15
			_rod(fore, "paint", Vector3(x, -1.32, 0.05), Vector3(x * 1.2, -1.62, 0.16), 0.085, 0.07)
			_spike(fore, "steel", Vector3(x * 1.2, -1.6, 0.16), Vector3(x * 1.2, -1.92, 0.02), 0.07)
		_arm.append(arm)
		_forearm.append(fore)
	_rest_arm = [Vector2(-0.3, -0.35), Vector2(-0.3, -0.35)]
	_swings = [Vector2(-2.75, -0.6), Vector2(-0.95, -0.1)]
	for i in 2:
		_leg(i, Vector3(0.58 if i == 0 else -0.58, 1.95, -0.35), 1.1, 1.05, 0.2, 1.0, PI * i, {"up": "paint", "r": 0.34, "joint": "steel", "toes": "paint"})


## The boss: a riveted red brute with a booster hammer for a right hand and a rocket pod on its back.
func _wrecker() -> void:
	_waist = Vector3(0, 3.75, 0)
	_hips = 3.6
	_pace = 2.4
	_raise = 0.6
	_sink = 1.7
	hull = _joint("Hull", _body, _waist)
	_box_on(hull, "paint", Vector3(1.9, 0.75, 1.4), Vector3(0, -0.15, 0))
	_wedge(hull, "paint", Vector3(0.9, 0.9, 0.5), Vector3(0, -0.45, 0.72), Vector3(180, 0, 0))
	_ribs(hull, Vector3(0, 0.25, 0), Vector3(0, 1.25, 0.1), 0.78, 0.86, 6, "dark", "dark")
	for k in 3:
		_box_on(hull, "steel", Vector3(0.8 - k * 0.1, 0.24, 0.3), Vector3(0, 0.4 + k * 0.3, 0.82))
	# the chest: one big slab with sloping plates over it
	_box_on(hull, "deep", Vector3(3.1, 1.9, 1.9), Vector3(0, 2.15, 0.05))
	for s in [-1.0, 1.0]:
		_box_on(hull, "paint", Vector3(1.5, 1.25, 0.45), Vector3(s * 0.77, 2.35, 1.0), Vector3(-10, s * 12, 0))
		_box_on(hull, "paint", Vector3(1.1, 0.7, 0.4), Vector3(s * 0.55, 1.45, 0.95), Vector3(14, s * 10, 0))
		_box_on(hull, "paint", Vector3(0.45, 1.6, 1.8), Vector3(s * 1.5, 2.1, 0), Vector3(0, 0, s * -8))
		for y in [1.95, 2.75]:
			for x in [0.25, 1.3]:
				_ball(hull, "steel", Vector3(s * x, y, 1.27 - x * 0.1), Vector3.ONE * 0.07)
		_rod(hull, "steel", Vector3(s * 0.5, 2.9, -0.95), Vector3(s * 0.62, 4.15, -1.25), 0.2, 0.17)
		_rod(hull, "dark", Vector3(s * 0.62, 4.05, -1.23), Vector3(s * 0.63, 4.2, -1.26), 0.21, 0.21)
	_ball(hull, "paint", Vector3(0, 2.9, -0.15), Vector3(1.55, 0.62, 1.1))
	_box_on(hull, "dark", Vector3(2.2, 1.6, 0.5), Vector3(0, 2.1, -1.05))
	for k in 4:
		_box_on(hull, "steel", Vector3(1.8, 0.14, 0.1), Vector3(0, 1.6 + k * 0.32, -1.33))
	var head := _joint("Head", hull, Vector3(0, 3.0, 0.75))
	_ball(head, "dark", Vector3(0, -0.05, 0.1), Vector3(0.62, 0.5, 0.6))
	_ball(head, "paint", Vector3(0, 0.28, 0.08), Vector3(0.72, 0.5, 0.76))
	_wedge(head, "paint", Vector3(1.15, 0.28, 0.4), Vector3(0, 0.22, 0.72), Vector3(0, 0, 0))
	_rod(head, "steel", Vector3(-0.34, -0.34, 0.42), Vector3(0.34, -0.34, 0.42), 0.17, 0.17)
	for s in [-1.0, 1.0]:
		_ball(head, "glow", Vector3(s * 0.27, 0.04, 0.66), Vector3(0.13, 0.07, 0.1))
		for k in 3:
			_box_on(head, "bone", Vector3(0.1, 0.16, 0.08), Vector3(s * (0.07 + k * 0.14), -0.14, 0.66 - k * 0.05))
			_box_on(head, "bone", Vector3(0.1, 0.14, 0.08), Vector3(s * (0.07 + k * 0.14), -0.3, 0.62 - k * 0.05))
	for i in 2:
		var s := 1.0 if i == 0 else -1.0
		var arm := _joint("Arm%d" % i, hull, Vector3(s * 2.2, 2.6, 0))
		_ball(arm, "paint", Vector3(s * 0.05, 0.12, 0), Vector3(0.95, 0.9, 1.0))
		_rod(arm, "deep", Vector3(s * 0.05, -0.3, 0), Vector3(s * 0.05, -0.48, 0), 0.9, 0.86)
		for k in 3:
			_ball(arm, "steel", Vector3(s * 0.78, 0.2, (k - 1) * 0.5), Vector3.ONE * 0.09)
		_ribs(arm, Vector3(0, -0.45, 0), Vector3(0, -1.55, 0), 0.46, 0.46, 7, "dark", "dark")
		var fore := _joint("Fore%d" % i, arm, Vector3(0, -1.65, 0))
		_ball(fore, "steel", Vector3.ZERO, Vector3.ONE * 0.48)
		_rod(fore, "paint", Vector3(0, -0.2, 0), Vector3(0, -1.55, 0), 0.56, 0.68)
		for k in 2:
			_rod(fore, "deep", Vector3(0, -0.6 - k * 0.5, 0), Vector3(0, -0.68 - k * 0.5, 0), 0.68, 0.7)
		if i == 0:
			_box_on(fore, "steel", Vector3(0.95, 0.75, 0.85), Vector3(0, -1.9, 0))
			for k in 4:
				_rod(fore, "dark", Vector3((k - 1.5) * 0.24, -2.2, 0.12), Vector3((k - 1.5) * 0.24, -2.5, -0.12), 0.14, 0.13)
		else:
			_booster(fore)
		_arm.append(arm)
		_forearm.append(fore)
	_rest_arm = [Vector2(-0.15, -0.45), Vector2(0.15, -1.45)]
	_swings = [Vector2(-2.7, -0.65), Vector2(-0.9, -0.4)]
	# the rocket pod, on a post behind its left shoulder
	var at := Vector3(1.15, 4.05, -0.75)
	_rod(hull, "dark", Vector3(at.x, 2.7, at.z), at, 0.22, 0.2)
	var pod := _joint("Pod", hull, at)
	mounts[0] = pod
	_box_on(pod, "paint", Vector3(1.35, 1.1, 1.7), Vector3.ZERO)
	_box_on(pod, "trim", Vector3(1.41, 1.16, 0.2), Vector3(0, 0, 0.5))
	_box_on(pod, "dark", Vector3(1.1, 0.8, 0.3), Vector3(0, 0, -0.9))
	for x in [-0.33, 0.33]:
		for y in [-0.26, 0.26]:
			_rod(pod, "dark", Vector3(x, y, 0.8), Vector3(x, y, 0.95), 0.25, 0.25)
			_rod(pod, "red", Vector3(x, y, 0.8), Vector3(x, y, 1.1), 0.18, 0.02)
	for i in 2:
		_leg(i, Vector3(0.95 if i == 0 else -0.95, 3.6, 0), 1.7, 1.55, 0.5, 1.0, PI * i, {"up": "dark", "r": 0.5, "joint": "steel", "toes": "boot"})


## Concept C of the hammer arms: a block with a steel face and two rocket motors on its back. The face leads
## the blow and the motors push from behind, so on a hanging arm the face looks backwards.
func _booster(fore: Node3D) -> void:
	_rod(fore, "steel", Vector3(0, -1.5, 0), Vector3(0, -2.1, 0), 0.34, 0.34)
	var h := _joint("Booster", fore, Vector3(0, -2.85, 0))
	heads[1] = h
	h.rotation.y = PI
	_box_on(h, "dark", Vector3(1.7, 1.7, 1.9), Vector3.ZERO)
	_box_on(h, "steel", Vector3(1.95, 1.95, 0.5), Vector3(0, 0, 1.1))
	_box_on(h, "steel", Vector3(1.7, 1.7, 0.2), Vector3(0, 0, 1.42))
	_box_on(h, "trim", Vector3(1.8, 1.8, 0.14), Vector3(0, 0, 0.78))
	_box_on(h, "trim", Vector3(1.8, 1.8, 0.1), Vector3(0, 0, -0.8))
	for s in [-1.0, 1.0]:
		_rod(h, "glow", Vector3(s * 0.83, 0, 0.1), Vector3(s * 0.9, 0, 0.1), 0.34, 0.34)
		_rod(h, "steel", Vector3(s * 0.42, 0, -0.95), Vector3(s * 0.42, 0, -1.55), 0.24, 0.42)
		_rod(h, "glow", Vector3(s * 0.42, 0, -1.5), Vector3(s * 0.42, 0, -1.56), 0.34, 0.34)
		var jet := MeshInstance3D.new()
		jet.mesh = CylinderMesh.new()
		jet.mesh.top_radius = 0.0
		jet.mesh.bottom_radius = 0.36 / SIZE
		jet.mesh.height = 2.2 / SIZE
		jet.mesh.radial_segments = 12
		var look := StandardMaterial3D.new()
		look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		look.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		look.albedo_color = Color(1.0, 0.55, 0.15, 0.8)
		jet.material_override = look
		jet.rotation.x = -PI / 2.0
		jet.position = Vector3(s * 0.42, 0, -2.6) / SIZE
		jet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		jet.visible = false
		_jets.append([h, jet])


# ---------- moving ----------

func gait(_run_now: float) -> float:
	return PI / _pace


## See MechModel.pose for what `m` holds.
func pose(delta: float, m: Dictionary) -> void:
	_walk = move_toward(_walk, clampf(m.speed * 4.0, 0.0, 1.0), delta * 6.0)
	_turn = move_toward(_turn, 0.0 if m.speed > 0.05 else clampf(m.turning, 0.0, 1.0), delta * 5.0)
	_air = move_toward(_air, 0.0 if m.on_floor else 1.0, delta * 8.0)
	var ground := 1.0 - _air
	var fall: float = m.fall * m.fall
	rotation.y = m.legs
	var bob := _pace * 0.05 * (0.5 - 0.5 * cos(2.0 * m.phase)) * _walk * ground
	var drop: float = bob + _pace * 0.04 * _walk + m.crouch * _hips * 0.5 + _sink * fall
	_lean = move_toward(_lean, (-0.3 if m.back else 1.0) * 0.12 * _walk, delta)
	hull.position = (_waist - Vector3(0, drop, 0)) / SIZE
	hull.rotation = Vector3(_lean + 0.45 * fall, angle_difference(m.legs, m.hull), 0.03 * sin(m.phase) * _walk * ground + 0.12 * fall)
	for l: Dictionary in _legs_of:
		var part := fposmod((m.phase + l.phase) / TAU, 1.0)
		var ahead := 0.0
		var up := 0.0
		if part < 0.5:
			ahead = _pace * (0.5 - 2.0 * part)
		else:
			var u := (part - 0.5) * 2.0
			ahead = _pace * (-0.5 + u * u * (3.0 - 2.0 * u))
			up = _raise * sin(PI * u)
		ahead = ahead * _walk * ground + l.home
		up = up * maxf(_walk, _turn) * ground
		l.root.position.y = (l.high - drop) / SIZE
		_bend(l, ahead, l.ankle + up - (l.high - drop) + 0.25 * _air * l.b)
	for i in _arm.size():
		var swing := (1.0 if i == 0 else -1.0) * sin(m.phase) * 0.35 * _walk * ground
		_arm[i].rotation.x = _rest_arm[i].x + swing - 0.5 * _air + 0.3 * fall
		_forearm[i].rotation.x = _rest_arm[i].y + 0.3 * swing + 0.3 * fall
	if fall == 0.0:
		_find_mounts(m.hull)
	elif mounts[1]:
		mounts[1].rotation.x = lerpf(mounts[1].rotation.x, 0.5, fall)
	_paint.albedo_color = _colour.lerp(WARN, 0.35 * warn).lerp(Color.WHITE, m.glow)
	_glow.emission_energy_multiplier = GLOW * (1.0 - fall) + 4.0 * warn
	if _light:
		_light.set_shader_parameter("body", _colour.lerp(WARN, 0.5 * warn))
		_light.set_shader_parameter("glow", m.glow)
		_blob.position.y = 0.05 - m.above


func reset() -> void:
	super()
	warn = 0.0
	_burn(0.0)


## Hip and knee for a foot `ahead` of the hip and `height` above it (below: negative). `knee` -1 bends it the other way.
func _bend(l: Dictionary, ahead: float, height: float) -> void:
	var far := minf(Vector2(ahead, height).length(), l.a + l.b - 0.001)
	var k := acos(clampf((far * far - l.a * l.a - l.b * l.b) / (2.0 * l.a * l.b), -0.8, 1.0))
	var hip: float = atan2(-ahead, -height) - l.knee * atan2(l.b * sin(k), l.a + l.b * cos(k))
	l.thigh.rotation.x = hip
	l.shin.rotation.x = l.knee * k
	l.foot.rotation.x = -hip - l.knee * k


func _rest_mounts() -> void:
	if who == GUNNER:
		spots[1] = ROWS[GUNNER].eyes
		reach[1] = barrel
	elif who == WRECKER:
		spots[0] = Vector3(-1.15, 7.8, 0.75)
		reach[0] = 1.1


## Shots also hit what sticks out of the round column: the head, the arms, the cannon.
func solids() -> Array:
	return _solid_bits.map(func(bit):
		var out := PackedVector3Array()
		for p in bit[1]:
			out.append(p * SIZE)
		return out)


func solid_at(i: int) -> Transform3D:
	return _solid_bits[i][0].global_transform.orthonormalized()


func _swing_poses(_i: int) -> Array:
	return _swings


func swing_arm(i: int, t: float) -> void:
	super(i, t)
	if who != WRECKER or i != 1:
		return
	var m := blow(i)
	if m.get("ram", false) and t >= 0.0 and t < m.windup + m.strike:
		# a ram: the hammer held up while the motors drive it along, then brought down
		var raised := smoothstep(0.0, m.windup * 0.5, t)
		var out := minf(smoothstep(0.35, 0.9, (t - m.windup) / m.strike), stops[i])
		var at: Vector2 = _rest_arm[i].lerp(RAM_HOLD, raised).lerp(_swings[1], out)
		_arm[i].rotation.x = at.x
		_forearm[i].rotation.x = at.y
	_burn(smoothstep(m.windup * 0.6, m.windup, t) * (1.0 - smoothstep(0.0, 0.25, t - m.windup - m.strike)) if t >= 0.0 else 0.0)


## The hammer's rocket motors: 0 off, 1 full.
func _burn(part: float) -> void:
	for j in _jets:
		if is_instance_valid(j[1]):
			j[1].visible = part > 0.01
			j[1].scale = Vector3(1, maxf(part, 0.01), 1)


# ---------- building ----------

## A joint that turns, `at` metres from its parent's. Shapes are put on it below, and _finish joins them up.
func _joint(title: String, parent: Node3D, at: Vector3) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.name = who.validate_node_name().replace("-", "") + title
	n.position = at / SIZE
	parent.add_child(n)
	_parts_of[n] = {}
	return n


## `look`: up = material of thigh and shin, r = how thick, joint, toes ("boot": the boss's), splay (radians), home.
func _leg(i: int, hip: Vector3, a: float, b: float, ankle: float, knee: float, phase: float, look: Dictionary) -> void:
	var r: float = look.r
	var root := Node3D.new()
	root.name = "%sRoot%d" % [who.replace("-", ""), i]
	root.position = hip / SIZE
	root.rotation.z = look.get("splay", 0.0)
	_body.add_child(root)
	var thigh := _joint("Thigh%d" % i, root, Vector3.ZERO)
	var shin := _joint("Shin%d" % i, thigh, Vector3(0, -a, 0))
	var sole := _joint("Foot%d" % i, shin, Vector3(0, -b, 0))
	var boot: bool = look.toes == "boot"
	_ball(thigh, look.joint, Vector3.ZERO, Vector3.ONE * r * 1.15)
	if boot:
		_ribs(thigh, Vector3(0, -0.2, 0), Vector3(0, -a + 0.2, 0), 0.5, 0.46, 7, "dark", "dark")
		_box_on(thigh, "paint", Vector3(1.15, 1.05, 1.15), Vector3(0, -0.6, 0.12))
		_box_on(thigh, "deep", Vector3(0.9, 0.7, 0.2), Vector3(0, -0.6, 0.74))
		_rod(shin, "paint", Vector3(0, -0.25, 0), Vector3(0, -b + 0.1, 0), 0.5, 0.72)
		_box_on(shin, "paint", Vector3(0.85, 0.75, 0.5), Vector3(0, -0.1, 0.4))
		_box_on(shin, "deep", Vector3(0.75, 0.8, 0.3), Vector3(0, -0.95, 0.56))
	else:
		_ball(thigh, look.up, Vector3(0, -a * 0.45, 0), Vector3(r, a * 0.55, r * 1.1))
		_rod(shin, look.up, Vector3.ZERO, Vector3(0, -b, 0), r * 0.75, r * 0.5)
	_ball(shin, look.joint, Vector3.ZERO, Vector3.ONE * r * (0.9 if boot else 0.8))
	_ball(sole, look.joint if not boot else "dark", Vector3.ZERO, Vector3.ONE * minf(r * 0.7, ankle))
	if boot:
		_box_on(sole, "deep", Vector3(1.15, 0.45, 1.3), Vector3(0, -0.2, 0.05))
		_box_on(sole, "steel", Vector3(1.2, 0.42, 0.75), Vector3(0, -0.29, 0.95))
		_wedge(sole, "steel", Vector3(1.0, 0.25, 0.6), Vector3(0, 0.05, 0.85), Vector3.ZERO)
	else:
		for k in 3:
			var x := (k - 1) * r * 0.75
			_rod(sole, look.up, Vector3(x * 0.4, -ankle * 0.35, 0), Vector3(x * 1.3, -ankle * 0.62, r * 1.7), ankle * 0.36, ankle * 0.32)
			_spike(sole, look.toes, Vector3(x * 1.3, -ankle * 0.66, r * 1.6), Vector3(x * 1.5, -ankle * 0.9, r * 2.5), ankle * 0.3)
		_rod(sole, look.up, Vector3(0, -ankle * 0.35, 0), Vector3(0, -ankle * 0.65, -r * 1.1), ankle * 0.36, ankle * 0.25)
	_legs_of.append({"root": root, "thigh": thigh, "shin": shin, "foot": sole, "a": a, "b": b, "knee": knee, "ankle": ankle,
		"home": look.get("home", 0.0), "phase": phase, "high": hip.y})
	foot.append(sole)


func _put(on: Node3D, look: String, mesh: PrimitiveMesh, t: Transform3D) -> void:
	if _made.has(who):
		return
	if not _parts_of[on].has(look):
		_parts_of[on][look] = SurfaceTool.new()
	_parts_of[on][look].append_from(mesh, 0, Transform3D(t.basis * (1.0 / SIZE), t.origin / SIZE))


func _finish() -> void:
	if not _made.has(who):
		var all := {}
		for n: MeshInstance3D in _parts_of:
			var mesh := ArrayMesh.new()
			var looks: Array = _parts_of[n].keys()
			for look in looks:
				_parts_of[n][look].commit(mesh)
			all[String(n.name)] = [mesh, looks]
		_made[who] = all
	for n: MeshInstance3D in _parts_of:
		var made: Array = _made[who][String(n.name)]
		n.mesh = made[0]
		for k in made[1].size():
			n.set_surface_override_material(k, _stuff[made[1][k]])
	_parts_of.clear()
	if not Tablet.on:
		for j in _jets:
			j[0].add_child(j[1])
	else:
		for j in _jets:
			j[1].free()
		_jets.clear()


func _ball(on: Node3D, look: String, at: Vector3, r: Vector3) -> void:
	var m := SphereMesh.new()
	m.radius = 1.0
	m.height = 2.0
	m.radial_segments = 20
	m.rings = 10
	_put(on, look, m, Transform3D(Basis.from_scale(r), at))


## A round bar from one spot to another, r1 thick at the start and r2 at the end.
func _rod(on: Node3D, look: String, from: Vector3, to: Vector3, r1: float, r2: float) -> void:
	var m := CylinderMesh.new()
	m.top_radius = r2
	m.bottom_radius = r1
	m.height = from.distance_to(to)
	m.radial_segments = 16
	m.rings = 0
	_put(on, look, m, Transform3D(_along(to - from), (from + to) / 2.0))


func _spike(on: Node3D, look: String, from: Vector3, to: Vector3, r: float) -> void:
	_rod(on, look, from, to, r, 0.0)


func _box_on(on: Node3D, look: String, size: Vector3, at: Vector3, tilt := Vector3.ZERO) -> void:
	var m := BoxMesh.new()
	m.size = size
	_put(on, look, m, Transform3D(Basis.from_euler(tilt * PI / 180.0), at))


## A block that slopes: full at the back and thin at the front (+Z).
func _wedge(on: Node3D, look: String, size: Vector3, at: Vector3, tilt: Vector3) -> void:
	var m := PrismMesh.new()
	m.left_to_right = 0.0
	m.size = Vector3(size.z, size.y, size.x)
	_put(on, look, m, Transform3D(Basis.from_euler(tilt * PI / 180.0) * Basis(Vector3.UP, -PI / 2.0), at))


## A dark core with rings round it, like a hose or a rib cage.
func _ribs(on: Node3D, from: Vector3, to: Vector3, r1: float, r2: float, count: int, core := "dark", ring := "deep") -> void:
	_rod(on, core, from, to, r1 * 0.9, r2 * 0.9)
	var turn := _along(to - from)
	for k in count:
		var t := (k + 0.5) / count
		var r := lerpf(r1, r2, t)
		var m := TorusMesh.new()
		m.outer_radius = r
		m.inner_radius = r * 0.72
		m.rings = 20
		m.ring_segments = 8
		_put(on, ring, m, Transform3D(turn, from.lerp(to, t)))


func _along(d: Vector3) -> Basis:
	var y := d.normalized()
	var x := (Vector3.RIGHT if absf(y.x) < 0.9 else Vector3.FORWARD).cross(y).normalized()
	return Basis(x, y, x.cross(y))


static var _scars: NoiseTexture2D

## Battle-worn metal: darker patches and scuffs than the players' paint has.
func _grit(c: Color) -> StandardMaterial3D:
	if not _scars:
		_scars = NoiseTexture2D.new()
		_scars.seamless = true
		_scars.generate_mipmaps = true
		_scars.noise = FastNoiseLite.new()
		_scars.noise.frequency = 0.03
		_scars.noise.fractal_octaves = 7
		_scars.noise.fractal_gain = 0.65
		_scars.color_ramp = Gradient.new()
		_scars.color_ramp.offsets = PackedFloat32Array([0.25, 0.5, 0.62, 0.8])
		_scars.color_ramp.colors = PackedColorArray([Color(1.0, 1.0, 1.0), Color(0.9, 0.89, 0.87), Color(0.74, 0.71, 0.68), Color(0.5, 0.46, 0.43)])
	var m := _worn(c)
	m.albedo_texture = _scars
	m.uv1_scale = Vector3.ONE * (4.0 if who == WRECKER else 9.0)
	m.metallic = 0.45
	m.roughness = 0.48
	return m
