class_name GarageBay
extends Node3D
## What stands behind the mechs in the garage, built from boxes. It sits where the garage's camera looks: x across,
## the mechs at x = -5.2 and 5.2, the camera down +z. `env` is the light and air that goes with it.

enum { STUDIO, HANGAR }

var env := Environment.new()
var _mats := {}


func _init(kind: int) -> void:
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.ssao_enabled = true
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_density = 1.0
	env.background_mode = Environment.BG_COLOR
	if kind == STUDIO:
		_studio()
	else:
		_hangar()


func _studio() -> void:
	env.background_color = Color("22304a")
	env.ambient_light_color = Color("8fa6c8")
	env.ambient_light_energy = 1.0
	env.fog_light_color = Color("22304a")
	env.fog_depth_begin = 15.0
	env.fog_depth_end = 40.0
	_box(Vector3(0, -0.5, -20), Vector3(200, 1, 120), "3b4d6e")
	_sun(Color("fff1da"), 1.9, Vector3(-48, -38, 0), true)
	_sun(Color("6fb4ff"), 0.9, Vector3(-20, 150, 0), false)


func _hangar() -> void:
	env.background_color = Color("0a0f18")
	env.ambient_light_color = Color("5c7396")
	env.ambient_light_energy = 0.75
	env.fog_light_color = Color("16202e")
	env.fog_depth_begin = 18.0
	env.fog_depth_end = 70.0
	_sun(Color("9fc0ff"), 0.35, Vector3(-60, 30, 0), false)
	_box(Vector3(0, -0.5, -4), Vector3(80, 1, 60), "2b3038", 0.55)                 # the floor
	_box(Vector3(0, 11, -13), Vector3(80, 24, 1), "343c48")                          # the back wall
	_box(Vector3(0, 22.5, -4), Vector3(80, 1, 40), "1b2028")                         # the roof
	for i in 9:                                                                      # ribs up the back wall
		_box(Vector3(-24.0 + i * 6.0, 11, -12.3), Vector3(0.5, 24, 0.5), "252b35")
	for side: float in [-1.0, 1.0]:
		var x := side * 5.2
		# the door each mech came in by, with its bay number, and the pad it stands on
		_box(Vector3(x, 6.5, -12.4), Vector3(8.4, 13, 0.4), "1d232c")
		for slat in 12:
			_box(Vector3(x, 0.8 + slat * 1.05, -12.15), Vector3(8.0, 0.16, 0.2), "2e3642")
		_box(Vector3(x, 13.4, -12.2), Vector3(9.2, 0.8, 0.6), "d3a02c")
		var number := Label3D.new()
		number.text = "01" if side < 0.0 else "02"
		number.font = load("res://fonts/chakra_petch_700.woff2")
		number.font_size = 400
		number.pixel_size = 0.01
		number.modulate = Color("e8edf5")
		number.outline_size = 0
		number.shaded = true
		number.position = Vector3(x, 16.6, -12.4)
		add_child(number)
		_round(Vector3(x, 0.06, 0), 4.3, 0.12, "3a4250")
		_round(Vector3(x, 0.1, 0), 4.55, 0.06, "d3a02c")
		_round(Vector3(x, 0.13, 0), 4.3, 0.06, "3a4250")
		# a tower either side with arms that hold the mech by the shoulders, and a walkway
		for hand: float in [-1.0, 1.0]:
			var tx := x + hand * 4.4
			for post: float in [-0.6, 0.6]:
				_box(Vector3(tx + post * hand, 7, -5.0 + post), Vector3(0.28, 14, 0.28), "b9472a" if side < 0.0 else "2a6c9a")
			for level in 5:
				_box(Vector3(tx, 2.0 + level * 2.8, -5.0), Vector3(1.6, 0.18, 1.6), "4a5362")
			_lamp(Vector3(tx, 6.3, -4.1), Color("ffd9a0"), 12.0, 4.0)
		_box(Vector3(x, 7.6, -5.6), Vector3(10.4, 0.2, 1.3), "4a5362")                   # walkway behind the shoulders
		_box(Vector3(x, 8.3, -6.2), Vector3(10.4, 0.08, 0.08), "d3a02c")                 # its rail
		# the light from above that picks the mech out
		var spot := SpotLight3D.new()
		spot.position = Vector3(x, 17.0, 6.0)
		spot.look_at_from_position(spot.position, Vector3(x, 2.5, 0))
		spot.light_color = Color("fff1da")
		spot.light_energy = 18.0
		spot.spot_range = 30.0
		spot.spot_angle = 26.0
		spot.shadow_enabled = true
		add_child(spot)
		# hazard stripes along the front of the bay
		for stripe in 9:
			_box(Vector3(x - 4.0 + stripe * 1.0, 0.02, 5.6), Vector3(0.5, 0.04, 0.5), "d3a02c")
	_box(Vector3(0, 9, -9.0), Vector3(1.6, 18, 1.6), "3c4552")                           # the pillar between the bays
	_box(Vector3(0, 18.4, -6.0), Vector3(60, 1.2, 1.4), "d3a02c")                         # the crane's beam
	_box(Vector3(-0.2, 17.2, -6.0), Vector3(2.6, 1.4, 2.0), "4a5362")                     # and its trolley
	_box(Vector3(-0.2, 14.4, -6.0), Vector3(0.12, 4.4, 0.12), "1b2028")
	_box(Vector3(-0.2, 12.0, -6.0), Vector3(0.9, 0.5, 0.5), "d3a02c")
	for strip in 6:                                                                   # strip lights in the roof
		_box(Vector3(-25.0 + strip * 10.0, 21.8, -3.0), Vector3(5.0, 0.15, 0.5), "dfe9ff", 1.0, 3.0)


func _mat(colour: String, rough: float, shine: float) -> StandardMaterial3D:
	var key := "%s %s %s" % [colour, rough, shine]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(colour)
		m.roughness = rough
		if shine > 0.0:
			m.emission_enabled = true
			m.emission = Color(colour)
			m.emission_energy_multiplier = shine
		_mats[key] = m
	return _mats[key]


func _box(at: Vector3, size: Vector3, colour: String, rough := 0.85, shine := 0.0) -> void:
	var b := MeshInstance3D.new()
	b.mesh = BoxMesh.new()
	b.mesh.size = size
	b.mesh.material = _mat(colour, rough, shine)
	b.position = at
	add_child(b)


func _round(at: Vector3, radius: float, high: float, colour: String) -> void:
	var c := MeshInstance3D.new()
	c.mesh = CylinderMesh.new()
	c.mesh.top_radius = radius
	c.mesh.bottom_radius = radius
	c.mesh.height = high
	c.mesh.radial_segments = 48
	c.mesh.material = _mat(colour, 0.7, 0.0)
	c.position = at
	add_child(c)


func _lamp(at: Vector3, colour: Color, reach: float, energy: float) -> void:
	var l := OmniLight3D.new()
	l.position = at
	l.light_color = colour
	l.omni_range = reach
	l.light_energy = energy
	add_child(l)
	_box(at, Vector3(0.5, 0.3, 0.5), "ffe2b0", 1.0, 4.0)


func _sun(colour: Color, energy: float, turned: Vector3, shadows: bool) -> void:
	var s := DirectionalLight3D.new()
	s.light_color = colour
	s.light_energy = energy
	s.shadow_enabled = shadows
	s.rotation_degrees = turned
	add_child(s)
