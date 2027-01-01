class_name GarageBay
extends Node3D
## What stands behind the mechs in the garage (the parent's pick, 2027-01-01): a worn, dimly lit hangar on PC, a plain
## studio on the tablet. Looks only. It sits where the garage's camera looks: x across, a mech at x = -across and one at
## x = across, the camera down +z. `env` is the light and air that goes with it.

enum { STUDIO, HANGAR }

## Worn steel and concrete without a single picture file: cloudy noise laid over the world gives stains, streaks down
## the walls, rust, seams between plates, dents that catch the light and puddles that mirror the lamps.
const WORN := """shader_type spatial;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform vec3 colour : source_color;
uniform float rust = 0.4;
uniform float metal = 0.5;
uniform float plate = 3.0;
uniform float wet = 0.0;
uniform float tread = 0.0;      // metres between the raised bars of steel tread plate, or 0 for none
varying vec3 wp;
varying vec3 wn;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
float cloud(vec3 p, float s) {
	vec3 a = abs(wn);
	a /= a.x + a.y + a.z;
	return texture(noise, p.yz * s).r * a.x + texture(noise, p.xz * s).r * a.y + texture(noise, p.xy * s).r * a.z;
}
void fragment() {
	float big = cloud(wp, 0.045);
	float mid = cloud(wp + 7.3, 0.23);
	float fine = cloud(wp + 3.1, 1.4);
	float upright = 1.0 - abs(wn.y);
	float streak = texture(noise, vec2((wp.x + wp.z) * 0.8, wp.y * 0.035)).r;
	vec3 c = colour * (0.55 + 0.6 * mid);
	c *= mix(1.0, 0.45 + 0.55 * smoothstep(0.35, 0.7, streak), upright * 0.85);
	float r = smoothstep(0.66 - rust * 0.22, 0.74, big * 0.55 + mid * 0.45 + (streak - 0.5) * 0.25 * upright);
	c = mix(c, mix(vec3(0.16, 0.06, 0.03), vec3(0.42, 0.18, 0.06), fine), clamp(r * rust * 1.8, 0.0, 1.0));
	if (plate > 0.0) {
		vec3 g = abs(fract(wp / plate + 0.5) - 0.5) * plate;
		vec3 a = abs(wn);
		float d = a.x > 0.5 ? min(g.y, g.z) : a.y > 0.5 ? min(g.x, g.z) : min(g.x, g.y);
		c *= 1.0 - 0.75 * smoothstep(0.05, 0.0, d);
		c *= 1.0 - 0.3 * smoothstep(0.5, 0.0, d) * mid;
	}
	float puddle = wet * smoothstep(0.40, 0.33, big) * step(0.5, wn.y);
	ALBEDO = c * (1.0 - 0.5 * puddle);
	ROUGHNESS = mix(clamp(0.5 + 0.45 * fine + r * 0.3, 0.0, 1.0), 0.05, puddle);
	METALLIC = metal * (1.0 - r) * (1.0 - puddle);
	float h = (mid * 0.6 + fine * 0.4) * (1.0 - puddle);
	float deep = 0.12;
	if (tread > 0.0 && wn.y > 0.5) {           // rows of short raised bars, every other one turned the other way
		vec2 p = wp.xz / tread;
		vec2 cell = floor(p);
		vec2 f = fract(p) - 0.5;
		float way = mod(cell.x + cell.y, 2.0) < 0.5 ? 0.7071 : -0.7071;
		vec2 t = vec2(f.x * 0.7071 + f.y * way, f.y * 0.7071 - f.x * way);
		float bar = smoothstep(0.46, 0.30, length(t * vec2(1.0, 3.4)));
		h = h * 0.25 + bar;
		deep = 0.5;
		ALBEDO *= 0.75 + 0.55 * bar * (1.0 - r);          // the tops are scuffed bright, the gaps hold the dirt
		ROUGHNESS = mix(ROUGHNESS, 0.28, bar * (1.0 - r));
	}
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 r1 = cross(dy, NORMAL);
	vec3 r2 = cross(NORMAL, dx);
	float det = dot(dx, r1);
	NORMAL = normalize(abs(det) * NORMAL - deep * sign(det) * (dFdx(h) * r1 + dFdy(h) * r2));
}"""

var env := Environment.new()
var across := 6.0
var _mats := {}


func _init(kind: int, half: float) -> void:
	across = half
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.background_mode = Environment.BG_COLOR
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_density = 1.0
	if kind == STUDIO:
		_studio()
	else:
		_hangar()


## The plain blue room of the first concept pictures. Nothing in it costs the tablet anything to speak of.
func _studio() -> void:
	env.background_color = Color("22304a")
	env.ambient_light_color = Color("8fa6c8")
	env.ambient_light_energy = 1.0
	env.fog_light_color = Color("22304a")
	env.fog_depth_begin = 15.0
	env.fog_depth_end = 40.0
	var ground := MeshInstance3D.new()
	ground.mesh = BoxMesh.new()
	ground.mesh.size = Vector3(200, 1, 120)
	ground.mesh.material = StandardMaterial3D.new()
	ground.mesh.material.albedo_color = Color("3b4d6e")
	ground.position = Vector3(0, -0.5, -20)
	add_child(ground)
	_sun(Color("fff1da"), 1.9, Vector3(-48, -38, 0), not Tablet.on)
	_sun(Color("6fb4ff"), 0.9, Vector3(-20, 150, 0), false)
	if not Tablet.on:
		env.glow_enabled = true
		env.ssao_enabled = true


func _hangar() -> void:
	env.background_color = Color("05070a")
	env.ambient_light_color = Color("46566e")
	env.ambient_light_energy = 0.55
	env.fog_light_color = Color("0c1118")
	env.fog_depth_begin = 20.0
	env.fog_depth_end = 80.0
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_hdr_threshold = 1.1
	env.ssao_enabled = true
	env.ssao_radius = 1.6
	env.ssao_intensity = 2.5
	env.ssr_enabled = true
	env.ssr_max_steps = 48
	env.volumetric_fog_enabled = true           # the haze that shows the beams of the lamps
	env.volumetric_fog_density = 0.018
	env.volumetric_fog_albedo = Color("9aa6b5")
	env.volumetric_fog_length = 60.0
	env.tonemap_white = 4.0

	var concrete := _worn("4a4d50", 0.2, 0.0, 6.0, 0.7)
	var wall := _worn("3a4148", 0.7, 0.55, 3.0)
	var dark := _worn("22262b", 0.5, 0.6, 0.0)
	var steel := _worn("5a6066", 0.3, 0.8, 0.0)
	var yellow := _worn("b98a1c", 0.5, 0.3, 0.0)
	var deck := _worn("6a7076", 0.22, 0.9, 2.15, 0.0, 0.2)       # steel tread plate, for the turntables
	_box(Vector3(0, -0.5, -4), Vector3(90, 1, 70), concrete)                       # the floor
	_box(Vector3(0, 12, -14), Vector3(90, 26, 1), wall)                             # the back wall
	_box(Vector3(0, 24.5, -4), Vector3(90, 1, 50), dark)                            # the roof
	for i in 13:                                                                    # girders up the back wall
		_box(Vector3(-36.0 + i * 6.0, 12, -13.2), Vector3(0.6, 26, 0.7), dark)
	for level in 3:                                                                 # and along it
		_box(Vector3(0, 7.5 + level * 6.0, -13.25), Vector3(90, 0.5, 0.5), dark)
	for side: float in [-1.0, 1.0]:
		var x := side * across
		var paint := _worn("8a2f1c" if side < 0.0 else "1f4f78", 0.45, 0.5, 0.0)
		# the door each mech came in by, its number stencilled above, and the turntable it stands on
		_box(Vector3(x, 7.0, -13.4), Vector3(9.0, 14, 0.5), dark)
		for slat in 13:
			_box(Vector3(x, 0.7 + slat * 1.05, -13.1), Vector3(8.6, 0.22, 0.25), steel)
		_box(Vector3(x, 14.4, -13.1), Vector3(10.0, 0.9, 0.7), yellow)
		var number := Label3D.new()
		number.text = "BAY 01" if side < 0.0 else "BAY 02"
		number.font = load("res://fonts/chakra_petch_700.woff2")
		number.font_size = 260
		number.pixel_size = 0.01
		number.modulate = Color(0.75, 0.77, 0.8, 0.7)
		number.outline_size = 0
		number.shaded = true
		number.position = Vector3(x, 17.2, -13.45)
		add_child(number)
		_round(Vector3(x, 0.05, 0), 4.6, 0.1, yellow)
		_round(Vector3(x, 0.09, 0), 4.3, 0.1, deck)
		# a service tower either side, cross-braced, with platforms, a rail and a work lamp
		for hand: float in [-1.0, 1.0]:
			var tx := x + hand * 4.9
			for px: float in [-0.7, 0.7]:
				for pz: float in [-0.7, 0.7]:
					_box(Vector3(tx + px, 8, -5.0 + pz), Vector3(0.22, 16, 0.22), paint)
			for level in 5:
				var y := 2.2 + level * 3.0
				_box(Vector3(tx, y, -5.0), Vector3(1.9, 0.14, 1.9), steel)
				_box(Vector3(tx, y + 1.0, -4.1), Vector3(1.9, 0.06, 0.06), yellow)
				_brace(Vector3(tx, y - 1.5, -4.3), Vector3(1.4, 3.0, 0), paint)
				_brace(Vector3(tx - hand * 0.7, y - 1.5, -5.0), Vector3(0, 3.0, 1.4), paint)
			_lamp(Vector3(tx - hand * 0.6, 6.9, -4.0), Color("ffc98a"), 11.0, 3.0)
			for cable in 3:                                                        # cables hanging off it
				_box(Vector3(tx - hand * (0.2 + cable * 0.25), 11.5 - cable * 1.3, -4.0), Vector3(0.05, 9.0 - cable * 2.6, 0.05), dark)
		_box(Vector3(x, 9.1, -6.1), Vector3(11.6, 0.16, 1.4), steel)                   # the walkway behind the shoulders
		_box(Vector3(x, 10.1, -5.5), Vector3(11.6, 0.07, 0.07), yellow)
		for post in 7:
			_box(Vector3(x - 5.4 + post * 1.8, 9.6, -5.5), Vector3(0.06, 1.0, 0.06), dark)
		# oil drums and a crate by the wall, and worn stripes along the front of the bay
		for drum in 3:
			_round(Vector3(x + side * (3.0 + drum * 1.0), 0.65, -11.2 + (drum % 2) * 0.7), 0.42, 1.3, paint if drum != 1 else steel)
		_box(Vector3(x - side * 3.4, 0.8, -11.0), Vector3(2.2, 1.6, 1.8), _worn("5d4a2e", 0.3, 0.0, 0.8))
		for stripe in 10:
			_box(Vector3(x - 4.5 + stripe * 1.0, 0.012, 5.8), Vector3(0.55, 0.03, 0.5), yellow)
		# the lamp overhead that picks the mech out, with its beam in the haze, and a cold one from behind for the edges
		_spot(Vector3(x - side * 1.5, 20.0, 7.0), Vector3(x, 2.5, 0), Color("ffe9cf"), 42.0, 24.0, true, 1.6)
		_spot(Vector3(x, 7.0, 15.0), Vector3(x, 3.0, 0), Color("dfe6f2"), 7.0, 30.0, false, 0.0)      # a little from the front, so no face is black
		_spot(Vector3(x + side * 3.0, 15.0, -10.0), Vector3(x, 3.0, 0), Color("9fc0ee"), 7.0, 34.0, false, 0.5)
	_box(Vector3(0, 10, -9.5), Vector3(1.8, 20, 1.8), wall)                             # the pillar between the bays
	_box(Vector3(0, 0.5, -8.3), Vector3(2.4, 1.0, 0.5), yellow)
	_box(Vector3(0, 20.4, -6.0), Vector3(70, 1.3, 1.5), yellow)                          # the crane's beam, trolley, chain and hook
	_box(Vector3(-0.3, 19.1, -6.0), Vector3(2.8, 1.5, 2.2), steel)
	_box(Vector3(-0.3, 16.2, -6.0), Vector3(0.1, 4.6, 0.1), dark)
	_box(Vector3(-0.3, 13.6, -6.0), Vector3(1.0, 0.6, 0.6), yellow)
	for wash in 6:                                                                   # lamps that wash the back wall
		var w := OmniLight3D.new()
		w.position = Vector3(-30.0 + wash * 12.0, 9.0, -11.0)
		w.light_color = Color("ffb36b")
		w.omni_range = 13.0
		w.light_energy = 2.2
		add_child(w)
	var tube := StandardMaterial3D.new()                                               # strip lights in the roof
	tube.albedo_color = Color("dfe9ff")
	tube.emission_enabled = true
	tube.emission = Color("cfe0ff")
	tube.emission_energy_multiplier = 2.5
	for strip in 7:
		_box(Vector3(-30.0 + strip * 10.0, 23.7, -3.0), Vector3(5.0, 0.15, 0.5), tube)


func _worn(colour: String, rust: float, metal: float, plate: float, wet := 0.0, tread := 0.0) -> ShaderMaterial:
	var key := "%s %s %s %s %s %s" % [colour, rust, metal, plate, wet, tread]
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = _shader()
		m.set_shader_parameter("noise", Deck.noise())
		m.set_shader_parameter("colour", Color(colour))
		m.set_shader_parameter("rust", rust)
		m.set_shader_parameter("metal", metal)
		m.set_shader_parameter("plate", plate)
		m.set_shader_parameter("wet", wet)
		m.set_shader_parameter("tread", tread)
		_mats[key] = m
	return _mats[key]


func _shader() -> Shader:
	if not _mats.has("shader"):
		_mats["shader"] = Shader.new()
		_mats["shader"].code = WORN
	return _mats["shader"]


func _box(at: Vector3, size: Vector3, paint: Material) -> MeshInstance3D:
	var b := MeshInstance3D.new()
	b.mesh = BoxMesh.new()
	b.mesh.size = size
	b.material_override = paint
	b.position = at
	add_child(b)
	return b


## A thin bar from corner to corner of a box this size, as on a tower.
func _brace(at: Vector3, size: Vector3, paint: Material) -> void:
	var b := _box(at, Vector3(0.1, size.length(), 0.1), paint)
	if size.x != 0.0:
		b.rotation.z = -atan2(size.x, size.y)
	else:
		b.rotation.x = atan2(size.z, size.y)


func _round(at: Vector3, radius: float, high: float, paint: Material) -> void:
	var c := MeshInstance3D.new()
	c.mesh = CylinderMesh.new()
	c.mesh.top_radius = radius
	c.mesh.bottom_radius = radius
	c.mesh.height = high
	c.mesh.radial_segments = 48
	c.material_override = paint
	c.position = at
	add_child(c)


func _lamp(at: Vector3, colour: Color, reach: float, energy: float) -> void:
	var l := OmniLight3D.new()
	l.position = at
	l.light_color = colour
	l.omni_range = reach
	l.light_energy = energy
	l.shadow_enabled = true
	l.light_volumetric_fog_energy = 0.4
	add_child(l)
	var glass := StandardMaterial3D.new()
	glass.albedo_color = colour
	glass.emission_enabled = true
	glass.emission = colour
	glass.emission_energy_multiplier = 5.0
	_box(at + Vector3(0, 0.25, -0.2), Vector3(0.5, 0.28, 0.3), glass)


func _spot(at: Vector3, to: Vector3, colour: Color, energy: float, angle: float, shadows: bool, haze: float) -> void:
	var s := SpotLight3D.new()
	add_child(s)
	s.look_at_from_position(at, to)
	s.light_color = colour
	s.light_energy = energy
	s.spot_range = 40.0
	s.spot_angle = angle
	s.spot_angle_attenuation = 0.6
	s.shadow_enabled = shadows
	s.light_volumetric_fog_energy = haze


func _sun(colour: Color, energy: float, turned: Vector3, shadows: bool) -> void:
	var s := DirectionalLight3D.new()
	s.light_color = colour
	s.light_energy = energy
	s.shadow_enabled = shadows
	s.rotation_degrees = turned
	add_child(s)
