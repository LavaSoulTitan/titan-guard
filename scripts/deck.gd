class_name Deck
extends RefCounted
## What the STEEL DECK arena looks like: a cargo platform out at sea (concept A, picked by the parent).
## Looks only. arena.gd decides where things are, how big they are and what stops a shot;
## every shape made here stays inside the box it is given, so shots stop where they seem to.

const STEEL := Color("4c6472")
const DARK := Color("26333c")
const YELLOW := Color("d99a1e")
const PALE := Color("aab4ba")
const LAMP := Color(1.0, 0.69, 0.29, 0.0)
const BOXES := [Color("b9472a"), Color("d3a02c"), Color("2a6c9a"), Color("4d8060")]
const SEA := -14.0                 # how far below the deck the water is

static var _noise: Texture2D
static var _paint: ShaderMaterial


# ---------- surfaces ----------

## One cloudy picture that repeats without a seam. Every surface uses it for wear, waves or clouds.
static func noise() -> Texture2D:
	if not _noise:
		var n := FastNoiseLite.new()
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.frequency = 0.02
		n.fractal_octaves = 6
		n.fractal_gain = 0.6
		var im := n.get_seamless_image(256, 256)
		im.generate_mipmaps()
		_noise = ImageTexture.create_from_image(im)
	return _noise


static func _shader(code: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = code
	m.set_shader_parameter("noise", noise())
	return m


## Painted, worn metal. The colour comes from the mesh (see MeshMaker).
static func paint() -> ShaderMaterial:
	if not _paint and Tablet.on:
		_paint = Tablet.paint()
	if not _paint:
		_paint = _shader("""shader_type spatial;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 w;
varying vec3 n;
void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec3 b = abs(n) / (abs(n.x) + abs(n.y) + abs(n.z));
	vec3 p = w * 0.16;
	float v = texture(noise, p.zy).r * b.x + texture(noise, p.xz).r * b.y + texture(noise, p.xy).r * b.z;
	float wear = 0.10 * smoothstep(0.3, 0.8, v) + 0.09 * smoothstep(0.60, 0.72, v);
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	ALBEDO = c * (1.0 - wear);
	ROUGHNESS = 0.62;
	METALLIC = 0.25;
	EMISSION = c * (1.0 - COLOR.a) * 3.0;
}""")
	return _paint


## Flat steel plates with rivets, a painted ring and a striped edge. No bumps and no painted shadows.
static func floor_paint(half := Arena.HALF, ring := Vector3(0, 0, 9)) -> ShaderMaterial:
	var m := _shader(Tablet.FLOOR if Tablet.on else """shader_type spatial;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec2 half_size;
uniform vec3 ring;
varying vec3 w;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float hash(vec2 q) { return fract(sin(dot(q, vec2(12.98, 78.23))) * 43758.5); }
float line(float d, float t) { return 1.0 - smoothstep(t, t + fwidth(d) * 1.3, abs(d)); }
void fragment() {
	vec2 c = w.xz / 6.0;
	vec2 f = abs(fract(c) - 0.5);
	vec2 aa = fwidth(c);
	vec2 l = smoothstep(vec2(0.4945) - aa * 1.3, vec2(0.4945), f);
	float worn = texture(noise, w.xz * 0.045).r;
	float fine = texture(noise, w.xz * 0.19).r;
	float t = 1.0 - (0.15 * smoothstep(0.3, 0.8, worn) + 0.12 * smoothstep(0.62, 0.7, worn)
		+ 0.15 * smoothstep(0.3, 0.8, fine) + 0.12 * smoothstep(0.62, 0.7, fine));
	vec3 a = mix(vec3(0.060, 0.085, 0.104), vec3(0.088, 0.119, 0.140), hash(floor(c))) * mix(0.62, 1.2, t);
	a = mix(a, vec3(0.12, 0.06, 0.03), smoothstep(0.62, 0.85, texture(noise, w.xz * 0.011).r) * 0.45);
	float r = length(w.xz - ring.xy);
	float e = max(abs(w.x) - half_size.x, abs(w.z) - half_size.y) + 5.0;
	vec3 yellow = vec3(0.75, 0.42, 0.026) * mix(0.5, 1.1, t);
	a = mix(a, yellow, max(line(r - ring.z, 0.18), line(e, 0.16)) * 0.85);
	float s = (w.x + w.z) * 0.28;
	float stripe = smoothstep(0.0, fwidth(s) * 1.3 + 0.01, abs(fract(s) - 0.5) - 0.25);
	a = mix(a, mix(vec3(0.02), yellow, stripe), step(0.6, e) * step(e, 2.4) * 0.8);
	a = mix(a, vec3(0.6) * t, line(w.z, 0.12) * step(ring.z, r) * step(e, 0.0) * 0.6);
	vec2 m = (0.5 - f) * 6.0;
	vec2 v = abs(fract(w.xz / 0.6) - 0.5) * 0.6;
	float rivet = m.x < m.y ? length(vec2(m.x - 0.26, v.y)) : length(vec2(m.y - 0.26, v.x));
	float ra = fwidth(w.x) + fwidth(w.z);
	a *= 1.0 - (1.0 - smoothstep(0.055, 0.055 + ra, rivet)) * 0.45 * (1.0 - smoothstep(0.05, 0.2, ra));
	a *= 1.0 - max(l.x, l.y) * 0.6;
	ALBEDO = a;
	METALLIC = 0.35;
	ROUGHNESS = mix(0.66, 0.42, t);
}""")
	m.set_shader_parameter("half_size", half)
	m.set_shader_parameter("ring", ring)
	return m


# ---------- pieces of cover ----------

static func cover(kind: String, size: Vector3, colours: Array) -> ArrayMesh:
	var m := MeshMaker.new()
	match kind:
		"containers":
			var high := size.y / colours.size()
			for k in colours.size():
				_container(m, Vector3(0, k * high - size.y / 2.0, 0), Vector3(size.x, high, size.z), colours[k])
		"barrier":
			_barrier(m, size)
		"crate":
			_crate(m, size)
		"gate":
			_gate(m, size)
		"beam":
			m.box(size - Vector3(0.3, 0.5, 0), Vector3.ZERO, DARK)
			for y in [-1.0, 1.0]:
				m.box(Vector3(size.x, 0.35, size.z), Vector3(0, y * (size.y - 0.35) / 2.0, 0), STEEL)
			for k in int(size.z / 1.6):
				m.box(Vector3(size.x - 0.05, size.y - 0.5, 0.2), Vector3(0, 0, -size.z / 2.0 + 0.9 + k * 1.6), STEEL)
	return m.done(paint())


static func _container(m: MeshMaker, base: Vector3, size: Vector3, c: Color) -> void:
	var turned := size.z > size.x
	var was := m.at
	m.at = was * Transform3D(Basis(Vector3.UP, PI / 2.0 if turned else 0.0), base)
	var l := maxf(size.x, size.z)
	var w := minf(size.x, size.z)
	var h := size.y
	var d := c.darkened(0.35)
	m.box(Vector3(l - 0.2, h - 0.2, w - 0.3), Vector3(0, h / 2, 0), d)
	var ribs := int(l / 0.42)
	for s in [-1.0, 1.0]:
		for i in ribs:
			m.box(Vector3(0.22, h - 0.5, 0.12), Vector3(-l / 2 + 0.35 + i * (l - 0.7) / (ribs - 1), h / 2, s * (w / 2 - 0.12)), c)
		for q in [-1.0, 1.0]:
			m.box(Vector3(0.3, h, 0.3), Vector3(s * (l / 2 - 0.15), h / 2, q * (w / 2 - 0.15)), c)
			m.box(Vector3(0.28, 0.3, w - 0.02), Vector3(s * (l / 2 - 0.15), h / 2 + q * (h / 2 - 0.16), 0), c)
			m.box(Vector3(l - 0.02, 0.3, 0.28), Vector3(0, h / 2 + q * (h / 2 - 0.16), s * (w / 2 - 0.15)), c)
			m.tube(0.05, h - 0.6, Vector3(s * (l / 2 - 0.06), h / 2, q * 0.45), PALE, Vector3.ZERO, 6)
	m.at = was


static func _barrier(m: MeshMaker, size: Vector3) -> void:
	var stone := Color("a9a69c")
	var y := -size.y / 2.0
	m.box(Vector3(size.x, 0.5, size.z), Vector3(0, y + 0.25, 0), stone)
	m.box(Vector3(size.x, size.y - 0.5, size.z * 0.6), Vector3(0, y + 0.25 + size.y / 2.0, 0), stone)
	var n := int(size.x / 0.9)
	for i in n:
		m.box(Vector3(0.45, 0.36, size.z * 0.6 + 0.04), Vector3(-size.x / 2 + 0.5 + i * (size.x - 1.0) / (n - 1), y + 1.55, 0),
			Color("e0a020") if i % 2 == 0 else Color("26262a"))


static func _crate(m: MeshMaker, size: Vector3) -> void:
	m.box(size - Vector3.ONE * 0.16, Vector3.ZERO, Color("4d5a63"))
	var e := Color("86929b")
	var q := size / 2.0 - Vector3.ONE * 0.1
	for a in [-1.0, 1.0]:
		for b in [-1.0, 1.0]:
			m.box(Vector3(size.x, 0.2, 0.2), Vector3(0, a * q.y, b * q.z), e)
			m.box(Vector3(0.198, size.y - 0.01, 0.198), Vector3(a * q.x, 0, b * q.z), e)
			m.box(Vector3(0.2, 0.2, size.z), Vector3(a * q.x, b * q.y, 0), e)


## A heavy door across the way through: steel plates with ribs and a striped band, thin along X.
static func _gate(m: MeshMaker, size: Vector3) -> void:
	m.box(size - Vector3(0.3, 0, 0), Vector3.ZERO, DARK)
	for s in [-1.0, 1.0]:
		var x: float = s * (size.x / 2.0 - 0.1)
		for k in 6:
			var z := -size.z / 2.0 + (k + 0.5) * size.z / 6.0
			for y in [-size.y * 0.3, size.y * 0.3]:
				m.box(Vector3(0.14, size.y * 0.34, size.z / 6.0 - 0.3), Vector3(x, y, z), STEEL)
			m.box(Vector3(0.2, size.y, 0.18), Vector3(x, 0, z + size.z / 12.0 - 0.09), DARK)
		m.box(Vector3(0.12, 1.3, size.z), Vector3(x, 0, 0), YELLOW)
		for k in int(size.z / 1.5):
			m.box(Vector3(0.16, 1.45, 0.5), Vector3(x, 0, -size.z / 2.0 + 0.75 + k * 1.5), DARK, Vector3(s * 35, 0, 0))


## A piece of the wall round the edge, with a rail on top that shots pass through.
## The side facing the deck is +Z or -Z of a long box, or +X or -X of a deep one.
static func wall(size: Vector3) -> ArrayMesh:
	var m := MeshMaker.new()
	m.at = Transform3D(Basis(Vector3.UP, PI / 2.0 if size.z > size.x else 0.0), Vector3.ZERO)
	var l := maxf(size.x, size.z)
	var w := minf(size.x, size.z)
	var h := size.y
	m.box(Vector3(l, h - 0.35, w - 0.3), Vector3(0, -0.175, 0), STEEL)
	m.box(Vector3(l, 0.35, w), Vector3(0, h / 2 - 0.175, 0), YELLOW)
	for x in [-l / 4.0, l / 4.0]:
		m.box(Vector3(4.2, 1.5, w - 0.2), Vector3(x, -0.1, 0), DARK)
		for p in [-l / 4.0 + 0.3, l / 4.0 - 0.3]:
			m.box(Vector3(0.6, h - 0.36, w - 0.02), Vector3(x + p, -0.18, 0), DARK)
			m.box(Vector3(0.4, 0.16, w), Vector3(x + p, h / 2 - 0.6, 0), LAMP)
		m.tube(0.08, 2.4, Vector3(x * 2.0 - signf(x) * 0.3, h / 2 + 1.2, 0), DARK, Vector3.ZERO, 6)
	for k in 3:
		m.tube(0.05, l, Vector3(0, h / 2 + 0.7 + k * 0.75, 0), PALE, Vector3(0, 0, 90), 6)
	return m.done(paint())


# ---------- everything outside the deck ----------

static func surroundings(to: Node3D, half := Arena.HALF) -> void:
	var far := MeshMaker.new()
	# the platform the deck stands on
	var legs := maxi(roundi(half.x / 13.0), 3)
	for i in legs:
		for z in [-half.y + 10.0, 0.0, half.y - 10.0]:
			far.tube(3.0, 14, Vector3(lerpf(-half.x + 10.0, half.x - 10.0, i / (legs - 1.0)), SEA + 5, z), STEEL, Vector3.ZERO, 16)
	for s in [-1.0, 1.0]:
		_crane(far, Vector3(-24 * s, SEA, -78 * s), s < 0, Color("d8742c"))
		_crane(far, Vector3(22 * s, SEA, -82 * s), s < 0, Color("2f7ea8"))
	for p in [Vector3(80, 0, -50), Vector3(-86, 0, 40), Vector3(-92, 0, -78), Vector3(84, 0, 84)]:
		_platform(far, p * Vector3(maxf(half.x / 60.0, 1.0), 1, 1.0 if half.x < 60.0 else 2.0))
	for s in [[Vector3(-20, SEA, -330), 80.0], [Vector3(190, SEA, -260), 60.0], [Vector3(-260, SEA, 200), 50.0], [Vector3(130, SEA, 330), 95.0]]:
		_ship(far, s[0], s[1])
	var n := MeshInstance3D.new()
	n.mesh = far.done(paint())
	n.name = "Far"
	to.add_child(n)
	var sea := MeshInstance3D.new()
	sea.name = "Sea"
	sea.mesh = PlaneMesh.new()
	sea.mesh.size = Vector2(3000, 3000)
	sea.position.y = SEA
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sea.material_override = _shader(Tablet.SEA if Tablet.on else """shader_type spatial;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 w;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float swell(vec2 p) {
	return texture(noise, p * 0.0060 + TIME * vec2(0.0030, 0.0012)).r * 1.7
		+ texture(noise, p * vec2(0.021, 0.029) - TIME * vec2(0.0022, 0.0060)).r * 0.6;
}
void fragment() {
	vec2 p = w.xz;
	float h = swell(p);
	vec3 n = vec3(h - swell(p + vec2(0.4, 0.0)), 0.5, h - swell(p + vec2(0.0, 0.4)));
	float d = length(w - CAMERA_POSITION_WORLD);
	n = normalize(mix(normalize(n), vec3(0.0, 1.0, 0.0), smoothstep(60.0, 500.0, d) * 0.85));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float foam = smoothstep(1.45, 1.85, h) * smoothstep(0.45, 0.75, texture(noise, p * 0.09).r) * 0.7;
	ALBEDO = mix(vec3(0.006, 0.057, 0.092), vec3(0.69, 0.81, 0.85), foam);
	ROUGHNESS = mix(0.14, 0.6, foam);
	SPECULAR = 0.6;
}""")
	sea.material_override.render_priority = 1      # drawn last, so what the deck hides costs nothing
	to.add_child(sea)


static func _crane(m: MeshMaker, pos: Vector3, turned: bool, c: Color) -> void:
	m.at = Transform3D(Basis(Vector3.UP, PI if turned else 0.0), pos)
	var d := c.darkened(0.4)
	for x in [-7.0, 7.0]:
		for z in [-9.0, 9.0]:
			m.box(Vector3(1.5, 48, 1.5), Vector3(x, 24, z), c)
		for y in [22.0, 38.0]:
			m.box(Vector3(1.2, 1.4, 18), Vector3(x, y, 0), c)
		m.bar(Vector3(x, 22, 8), Vector3(x, 38, -8), 0.7, d)
	for x in [-3.0, 3.0]:
		m.box(Vector3(1.3, 2.0, 66), Vector3(x, 48, 12), c)
	for q in 12:
		m.box(Vector3(6, 0.7, 0.7), Vector3(0, 48, -18 + q * 5.6), d)
	m.box(Vector3(1.4, 16, 1.4), Vector3(0, 56, -6), c)
	for z in [40.0, -18.0]:
		m.bar(Vector3(0, 63, -6), Vector3(0, 49, z), 0.3, DARK)
	m.box(Vector3(5, 3.4, 4), Vector3(0, 45, 16), d)
	m.box(Vector3(10, 5, 8), Vector3(0, 51.5, -14), Color("cfd6da"))
	m.at = Transform3D.IDENTITY


static func _platform(m: MeshMaker, pos: Vector3) -> void:
	m.at = Transform3D(Basis.IDENTITY, pos)
	m.box(Vector3(40, 4, 40), Vector3(0, -2, 0), Color("3a4952"))
	for x in [-15.0, 15.0]:
		for z in [-15.0, 15.0]:
			m.tube(2.4, 16, Vector3(x, -11, z), Color("6d7f89"), Vector3.ZERO, 14)
	for k in 5:
		m.box(Vector3(16 - k * 2, 4.4, 12 - k), Vector3(-6, 2.2 + k * 4.6, 0), Color("6d7f89") if k % 2 == 0 else Color("c9d1d5"))
		m.box(Vector3(16.3 - k * 2, 1.0, 12.3 - k), Vector3(-6, 2.8 + k * 4.6, 0), Color("16242c"))
	m.tube(0.4, 16, Vector3(-6, 31, 0), Color("3a4952"))
	for k in 3:
		_container(m, Vector3(12, k * 3.7, -6 + k), Vector3(9, 3.7, 3.6), BOXES[k])
	m.at = Transform3D.IDENTITY


static func _ship(m: MeshMaker, pos: Vector3, turn: float) -> void:
	m.at = Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), pos)
	m.box(Vector3(14, 11, 90), Vector3(0, 5, 0), Color("7c2f28"))
	m.box(Vector3(12, 16, 10), Vector3(0, 18, 36), Color("d5dadd"))
	for k in 9:
		m.box(Vector3(12, 5.0 + (k * 5) % 7, 6.6), Vector3(0, 14, -38 + k * 7.6), BOXES[k % 4])
	m.at = Transform3D.IDENTITY


static func light(to: Node3D) -> void:
	var sky := _shader(Tablet.SKY if Tablet.on else """shader_type sky;
uniform sampler2D noise : repeat_enable, filter_linear;
float cloud(vec2 q) { return texture(noise, q * 0.045).r * 0.65 + texture(noise, q * 0.13).r * 0.35; }
void sky() {
	float y = EYEDIR.y;
	vec3 c = mix(vec3(0.49, 0.65, 0.77), vec3(0.02, 0.13, 0.40), pow(max(y, 0.0), 0.55));
	vec2 q = EYEDIR.xz / (max(y, 0.0) + 0.12);
	float n = cloud(q);
	float lit = clamp(0.6 + (n - cloud(q + 0.25)) * 4.0, 0.0, 1.0);
	c = mix(c, mix(vec3(0.44, 0.52, 0.63), vec3(1.0, 0.95, 0.87), lit), smoothstep(0.50, 0.68, n) * smoothstep(0.01, 0.10, y) * 0.92);
	COLOR = mix(c, vec3(0.44, 0.60, 0.71), smoothstep(0.02, -0.03, y));
}""")
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 5.0
	env.ssao_enabled = true
	env.ssao_radius = 1.8
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_hdr_threshold = 1.2
	env.fog_enabled = true
	env.fog_light_color = Color("a9c0cf")
	env.fog_density = 0.0011
	env.fog_sky_affect = 0.0
	Tablet.set_sky(env)
	var we := WorldEnvironment.new()
	we.name = "Sky"
	we.environment = env
	to.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-44, 58, 0)
	sun.light_color = Color("fff0d8")
	sun.light_energy = 2.1
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 130.0
	Tablet.set_sun(sun)
	sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	to.add_child(sun)
	var fill := DirectionalLight3D.new()       # soft blue light on the shaded side
	fill.rotation_degrees = Vector3(-30, -120, 0)
	fill.light_color = Color("9cc4ff")
	fill.light_energy = 0.35
	fill.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	to.add_child(fill)
