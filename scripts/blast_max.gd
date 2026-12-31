class_name BlastMax
extends Node3D
## The MAX level of EFFECTS, for a PC with a strong graphics card. Never made on the tablet.
## A rocket draws a thin, twisting line of pale smoke behind a small flame. A blast is a short hot flash, a ripple in
## the air, a ring of dust racing over the deck, grey smoke that rises and thins, sparks, burning bits that each draw
## a line of smoke, and a burn mark with embers. Looks only: shots.gd decides who is hurt.
##
## Smoke is soft flat patches that always face the camera (their paint gives them lumps, sunlight and soft edges where
## they meet something). Everything is made once and reused. Nothing flashes: a blast's light comes up once and goes
## down slowly, and a blast soon after another lights up less (LIGHT_REST), so quick blasts never flicker.
const PUFFS := 768           # patches for blasts: smoke, dust, haze and flash, about 114 a blast
const THREADS := 8192        # small patches for the thin lines of smoke
const SPARKS := 256
const TRAIL_GAP := 0.2       # metres between the patches of a rocket's trail
const TRAIL_LIFE := 3.2      # seconds a rocket's trail hangs in the air
const TRAIL_TWIST := 1.9     # how tightly the trail winds, turns of an angle per metre
const BIT_GAP := 0.3         # metres between the patches behind a burning bit
const BIT_SMOKES := 1.3      # seconds a burning bit smokes for
const LIGHT_PEAK := 24.0
const LIGHT_REST := 0.7      # seconds: a blast sooner than this after the last one is dimmer
const MARK_TIME := 25.0      # seconds a burn mark takes to fade
const MARK_SIZE := 7.0

const PUFF := """
shader_type spatial;
render_mode BLEND, depth_draw_never, cull_disabled, unshaded, shadows_disabled;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform vec3 sun = vec3(0.4, 0.8, 0.45);
instance uniform vec4 tint = vec4(1.0);      // its colour when new
instance uniform vec4 tint2 = vec4(1.0);     // and when old
instance uniform vec4 hot = vec4(0.0);       // fire seen inside it: colour, and how much
instance uniform vec4 lamp = vec4(0.0);      // light from the blast on it
instance uniform vec4 clock = vec4(0.0);     // seconds old, a number of its own, seconds to turn old, seconds it lasts
instance uniform vec4 rates = vec4(1.0, 1.0, 0.0, 0.0);      // seconds for the fire to cool, for the light to dim, to fade in; how worn it starts
varying float eye_z;
void vertex() {
	float sx = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * sx, INV_VIEW_MATRIX[1] * sx, INV_VIEW_MATRIX[2] * sx, MODEL_MATRIX[3]);
	eye_z = -(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z;
}
void fragment() {
	float t = clock.x;
	float seed = clock.y;
	vec4 now = mix(tint, tint2, clamp(t / max(clock.z, 0.001), 0.0, 1.0));
	float age = clamp(rates.w + t / max(clock.w, 0.001), 0.0, 1.0);
	vec2 uv = UV - 0.5;
	float a = seed * 6.2832;
	vec2 r = mat2(vec2(cos(a), -sin(a)), vec2(sin(a), cos(a))) * uv;
	float n1 = texture(noise_tex, r * 0.8 + vec2(seed * 3.71, seed * 1.37)).r;
	float n2 = texture(noise_tex, r * 2.1 + vec2(seed * 9.13, seed * 5.9)).r;
	float n3 = texture(noise_tex, r * 4.6 + vec2(seed * 2.3, seed * 7.7)).r;
	float lump = n1 * 0.55 + n2 * 0.3 + n3 * 0.15;
	float d = length(uv) * 2.0;
	float body = smoothstep(1.0, 0.35, d + (lump - 0.5) * 1.1);
	// it wears away from its edges and its thin places as it gets old
	float worn = smoothstep(age * 1.15 - 0.25, age * 1.15 + 0.2, lump * 0.8 + (1.0 - d) * 0.35);
	float alpha = body * worn * now.a * (1.0 - smoothstep(0.8, 1.0, age));
	if (rates.z > 0.0) {
		alpha *= smoothstep(0.0, rates.z, t);
	}
	vec3 col = now.rgb;
#ifdef SMOKE
	// a made-up roundness, with the lumps of the noise on it, lit by the sun
	vec3 nrm = normalize(vec3(uv.x * 2.0 + (n2 - 0.5) * 1.2, -uv.y * 2.0 + (n3 - 0.5) * 1.2, sqrt(max(1.0 - d * d, 0.05))));
	vec3 l = normalize((VIEW_MATRIX * vec4(sun, 0.0)).xyz);
	float lit = mix(0.6, 1.6, smoothstep(-0.6, 0.95, dot(nrm, l)));      // smoke lets light through, so its shaded side is not black
	col *= lit * (0.75 + lump * 0.5);
	col += lamp.rgb * lamp.a * exp(-t / rates.y) * (0.4 + 0.6 * smoothstep(-0.2, 1.0, -nrm.y));
	// fire inside: broad glowing folds, with the dark smoke curling over them
	float heat = hot.a * exp(-t / rates.x);
	float folds = n1 * 0.55 + n2 * 0.45 + (1.0 - d) * 0.3;
	float fire = smoothstep(1.02 - heat * 1.05, 1.22 - heat * 0.9, folds) * step(0.01, heat);
	col = mix(col, hot.rgb * (0.55 + 0.9 * fire), fire);
#endif
	float depth = textureLod(depth_tex, SCREEN_UV, 0.0).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	float soft = clamp((-behind.z / behind.w - eye_z) / 0.9, 0.0, 1.0);
	ALBEDO = col;
	ALPHA = alpha * soft;
}
"""
## The thin lines of smoke: thousands of small patches drawn as one, each growing old by itself from the time it was made.
const THREAD := """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform vec3 sun = vec3(0.4, 0.8, 0.45);
uniform float time_now = 0.0;
uniform float spread = 0.45;      // metres it drifts out, the way it was thrown
uniform float rise = 0.3;         // metres it drifts up
varying float eye_z;
varying float age;
varying float secs;
varying float seed;
void vertex() {
	// INSTANCE_CUSTOM: the time it was made, a number of its own, seconds it lasts, how much it grows
	secs = time_now - INSTANCE_CUSTOM.x;
	age = secs / max(INSTANCE_CUSTOM.z, 0.001);
	seed = INSTANCE_CUSTOM.y;
	float live = step(0.0, secs) * step(age, 1.0);
	float settle = 1.0 - exp(-secs * 0.9);
	float sx = length(MODEL_MATRIX[0].xyz);
	vec3 out_way = MODEL_MATRIX[0].xyz / max(sx, 0.0001);
	sx *= (1.0 + INSTANCE_CUSTOM.w * (1.0 - exp(-secs * 1.4))) * live;
	vec4 at = MODEL_MATRIX[3];
	at.xyz += out_way * spread * settle + vec3(0.0, rise * settle, 0.0);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * sx, INV_VIEW_MATRIX[1] * sx, INV_VIEW_MATRIX[2] * sx, at);
	eye_z = -(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z;
}
void fragment() {
	vec2 uv = UV - 0.5;
	float a = seed * 6.2832;
	vec2 r = mat2(vec2(cos(a), -sin(a)), vec2(sin(a), cos(a))) * uv;
	float n1 = texture(noise_tex, r * 0.8 + vec2(seed * 3.71, seed * 1.37)).r;
	float n2 = texture(noise_tex, r * 2.1 + vec2(seed * 9.13, seed * 5.9)).r;
	float lump = n1 * 0.6 + n2 * 0.4;
	float d = length(uv) * 2.0;
	float body = smoothstep(1.0, 0.3, d + (lump - 0.5) * 1.0);
	float worn = smoothstep(age * 1.1 - 0.25, age * 1.1 + 0.2, lump * 0.8 + (1.0 - d) * 0.35);
	vec3 nrm = normalize(vec3(uv.x * 2.0 + (n2 - 0.5), -uv.y * 2.0 + (n1 - 0.5), sqrt(max(1.0 - d * d, 0.05))));
	vec3 l = normalize((VIEW_MATRIX * vec4(sun, 0.0)).xyz);
	vec3 col = COLOR.rgb * mix(0.7, 1.25, smoothstep(-0.6, 0.95, dot(nrm, l)));
	col += vec3(1.0, 0.6, 0.3) * 0.9 * exp(-secs / 0.12);      // new smoke is lit by the flame that made it
	float depth = textureLod(depth_tex, SCREEN_UV, 0.0).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	float soft = clamp((-behind.z / behind.w - eye_z) / 0.5, 0.0, 1.0);
	ALBEDO = col;
	ALPHA = body * worn * COLOR.a * (1.0 - age) * soft;
}
"""
const SPARK := """
shader_type spatial;
render_mode unshaded, shadows_disabled;
void fragment() {
	ALBEDO = COLOR.rgb * COLOR.a * 7.0;
}
"""
## The ripple in the air that races out from a blast: it bends what is seen through its edge.
const WARP := """
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled;
uniform sampler2D screen : hint_screen_texture, filter_linear;
instance uniform float strength = 0.0;
void fragment() {
	float edge = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.5);
	vec2 push = normalize(NORMAL.xy + vec2(0.0001)) * edge * strength;
	ALBEDO = texture(screen, SCREEN_UV - push).rgb * (1.0 + edge * 0.25);
	ALPHA = smoothstep(0.02, 0.25, edge) * step(0.0001, strength);
}
"""
const SCORCH := """
shader_type spatial;
render_mode blend_mix, depth_draw_never, unshaded, shadows_disabled;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
instance uniform float ember = 0.0;
instance uniform float fade = 1.0;
void fragment() {
	vec2 uv = UV - 0.5;
	float d = length(uv) * 2.0;
	float ang = atan(uv.y, uv.x);
	float n = texture(noise_tex, uv * 1.7 + 0.3).r;
	float rays = texture(noise_tex, vec2(ang * 0.9, 0.2)).r;
	float burnt = smoothstep(1.0, 0.15, d + (n - 0.5) * 0.5 + (rays - 0.5) * 0.7 * d);
	float glow = smoothstep(0.62, 0.8, texture(noise_tex, uv * 5.0).r) * smoothstep(0.5, 0.0, d) * ember;
	ALBEDO = mix(vec3(0.015, 0.014, 0.013), vec3(3.0, 0.9, 0.15), glow);
	ALPHA = clamp(burnt * 0.92 + glow, 0.0, 1.0) * fade;
}
"""

var blasts: Blasts           # for the wreckage it shares, and the rockets it follows
var _now := 0.0
var _last_blast := -100.0
var _puffs := []             # {node, t, life, at, way, k0, k1, tau, rise, drift, s0, s1, sg, seed, turn}
var _next_puff := 0
var _smoke: ShaderMaterial
var _fire: ShaderMaterial
var _thread_look: ShaderMaterial
var _threads: MultiMesh
var _next_thread := 0
var _sparks: MultiMesh
var _flying := []            # {at, vel, t, life} for each spark
var _next_spark := 0
var _burning := []           # {bit, left, last}: the bits of wreckage that are drawing smoke
var _lights := []            # {node, t, peak}
var _next_light := 0
var _warps := []             # {node, t}
var _next_warp := 0
var _marks := []             # {node, t}
var _next_mark := 0
var _rockets := []           # for each of the rockets in shots.gd: {live, last, flown, flames, light}
var _heat := Gradient.new()
var _patch := QuadMesh.new()
var threads_made := 0        # how many patches of thin smoke have been laid (for the tests)


func _ready() -> void:
	_heat.offsets = PackedFloat32Array([0.0, 0.25, 0.5, 0.75, 1.0])
	_heat.colors = PackedColorArray([Color(0.25, 0.03, 0.01), Color(1.6, 0.25, 0.03), Color(3.2, 1.0, 0.12), Color(4.5, 2.6, 0.6), Color(6.0, 5.0, 3.0)])
	var noise := NoiseTexture2D.new()
	noise.width = 256
	noise.height = 256
	noise.seamless = true
	noise.generate_mipmaps = true
	noise.noise = FastNoiseLite.new()
	noise.noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.noise.frequency = 0.012
	noise.noise.fractal_octaves = 4
	_smoke = _paint(PUFF.replace("BLEND", "blend_mix"), noise, "#define SMOKE\n")
	_fire = _paint(PUFF.replace("BLEND", "blend_add"), noise)
	_thread_look = _paint(THREAD, noise)
	var patch := _patch
	patch.custom_aabb = AABB(Vector3.ONE * -0.75, Vector3.ONE * 1.5)      # it turns to face the camera, so it is never flat on
	for i in PUFFS:
		var n := _thing(patch, _smoke)
		_puffs.append({"node": n, "t": 0.0, "life": 0.0})
	_threads = _many(patch, THREADS, _thread_look)
	var streak := BoxMesh.new()
	_sparks = _many(streak, SPARKS, _paint(SPARK, null))
	for i in SPARKS:
		_flying.append({"at": Vector3.ZERO, "vel": Vector3.ZERO, "t": 0.0, "life": 0.0})
	for i in 3:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.8, 0.55)
		l.omni_range = 34.0
		l.shadow_enabled = true
		l.visible = false
		add_child(l)
		_lights.append({"node": l, "t": 0.0, "peak": 0.0})
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	var bend := _paint(WARP, null)
	bend.render_priority = -1          # drawn before the smoke, which it would otherwise paint over
	for i in 3:
		_warps.append({"node": _thing(ball, bend), "t": 1.0})
	var flat := PlaneMesh.new()
	flat.size = Vector2.ONE
	var burn := _paint(SCORCH, noise)
	burn.render_priority = -1
	for i in 8:
		_marks.append({"node": _thing(flat, burn), "t": MARK_TIME})
	_find_sun.call_deferred()


## The smoke is lit from where the arena's sun is.
func _find_sun() -> void:
	for l: DirectionalLight3D in get_tree().root.find_children("*", "DirectionalLight3D", true, false):
		var to_sun := l.global_basis.z
		_smoke.set_shader_parameter("sun", to_sun)
		_thread_look.set_shader_parameter("sun", to_sun)
		return


## A rocket blew up here. on_floor: near enough to the deck to raise a ring of dust and leave a burn mark.
func burst(at: Vector3, on_floor: bool) -> void:
	var calm := clampf((_now - _last_blast) / LIGHT_REST, 0.3, 1.0)
	_last_blast = _now
	var l: Dictionary = _lights[_next_light]
	_next_light = (_next_light + 1) % _lights.size()
	l.t = 0.0
	l.peak = LIGHT_PEAK * calm
	l.node.position = at + Vector3(0, 1.2, 0)
	l.node.light_energy = 0.0
	l.node.visible = true
	var w: Dictionary = _warps[_next_warp]
	_next_warp = (_next_warp + 1) % _warps.size()
	w.t = 0.0
	w.node.position = at + Vector3(0, 0.8, 0)
	for i in 8:
		var p := _puff(_fire, at + Vector3(0, 0.9, 0), _way(-0.1, 1.0), 0.35)
		p.k1 = 1.6
		p.s0 = 2.2
		p.s1 = 2.4
		_colour(p, Color(6.0, 5.0, 3.0, 0.9 * calm), Color(1.6, 0.3, 0.04, 0.0), 0.35)
	# a low, wide burst of dirt and smoke: grey-brown, with fire in it only for a moment
	for i in 48:
		var far := randf()
		var way := _way(0.0, 0.9)
		way.y *= 0.75
		var p := _puff(_smoke, at + Vector3(0, 0.6, 0), way, 3.8)
		var big := randf_range(0.7, 1.25)
		p.k0 = 0.5
		p.k1 = 4.4 * pow(far, 0.6)
		p.rise = 1.4
		p.drift = Vector3(0.5, 0.0, 0.3) * far
		p.s0 = 1.6 * big
		p.s1 = 2.4 * big
		p.sg = 0.18
		_colour(p, _lin(Color(0.36, 0.33, 0.29), 0.9), _lin(Color(0.6, 0.58, 0.55), 0.55), 1.8,
				Color(_heat.sample(0.35 + 0.5 * (1.0 - far)), 1.2 * (1.0 - far)), Color(1.0, 0.7, 0.4, 0.7), Vector4(0.18, 0.18, 0.0, 0.0))
	if on_floor:
		var k: Dictionary = _marks[_next_mark]
		_next_mark = (_next_mark + 1) % _marks.size()
		k.t = 0.0
		k.node.position = Vector3(at.x, 0.03 + 0.004 * _next_mark, at.z)      # so two never flicker through each other
		k.node.rotation.y = randf() * TAU
		k.node.visible = true
		# the ring of dust, fast and flat, out to a little past where the blast reaches
		for i in 48:
			var ang := randf() * TAU
			var size := randf_range(0.8, 1.05)
			var p := _puff(_smoke, Vector3(at.x, randf_range(0.2, 0.7), at.z), Vector3(cos(ang), 0, sin(ang)), 2.6)
			p.k0 = 2.0 * size
			p.k1 = (Tuning.BLAST_REACH + 1.0) * size
			p.tau = 0.3
			p.rise = 0.15
			p.s0 = randf_range(1.2, 2.2)
			p.sg = 1.3
			_colour(p, _lin(Color(0.58, 0.54, 0.48), 0.8), _lin(Color(0.58, 0.54, 0.48), 0.08), 2.6, Color(0, 0, 0, 0), Color(1.0, 0.7, 0.4, 0.5), Vector4(1.0, 0.18, 0.0, 0.0))
	# thin haze left hanging
	for i in 10:
		var p := _puff(_smoke, at + Vector3(randf_range(-5, 5), randf_range(0.8, 4.0), randf_range(-5, 5)), Vector3.ZERO, 4.5)
		p.drift = Vector3(0.5, 0.25, 0.2)
		p.s0 = randf_range(3.0, 5.0)
		_colour(p, _lin(Color(0.5, 0.48, 0.45), 0.3), _lin(Color(0.5, 0.48, 0.45), 0.2), 4.5, Color(0, 0, 0, 0), Color(0, 0, 0, 0), Vector4(1.0, 1.0, 1.2, randf_range(0.2, 0.45)))
	sparks(at + Vector3(0, 0.6, 0), Vector3.ZERO, 40)
	# burning bits thrown high, each drawing a line of smoke behind it; they bounce and lie on the deck like other wreckage
	for i in 8:
		var bit := blasts.burning_bit(at + Vector3(0, 0.8, 0), _way(0.45, 1.0) * randf_range(13.0, 24.0))
		_burning.append({"bit": bit, "left": BIT_SMOKES, "last": bit.node.position})


## A burst of sparks. way: they lean that way (a hammer blow), or fly out all round (zero).
func sparks(at: Vector3, way: Vector3, count: int) -> void:
	for i in count:
		var s: Dictionary = _flying[_next_spark]
		_next_spark = (_next_spark + 1) % SPARKS
		s.at = at
		s.vel = (_way(0.0, 0.8) + way * 1.2).normalized() * randf_range(14.0, 40.0)
		s.t = 0.0
		s.life = randf_range(0.2, 0.6)


## The dust of a crate bursting apart.
func cloud(middle: Vector3, size: Vector3) -> void:
	for i in 12:
		var p := _puff(_smoke, middle + Vector3(randf_range(-0.5, 0.5), randf_range(-0.4, 0.4), randf_range(-0.5, 0.5)) * size, _way(0.0, 1.0), 2.4)
		p.k1 = randf_range(0.6, 1.6)
		p.tau = 0.25
		p.rise = randf_range(0.5, 1.2)
		p.s0 = randf_range(1.2, 2.0)
		p.sg = 0.5
		_colour(p, _lin(Color(0.5, 0.47, 0.42), 0.75), _lin(Color(0.55, 0.53, 0.5), 0.2), 2.4)


## How many patches of blast smoke are showing (for the tests).
func puffs_out() -> int:
	return _puffs.filter(func(p): return p.t < p.life).size()


## How bright the blast lights are, added up (for the tests: it must rise once and fall slowly).
func glare() -> float:
	var sum := 0.0
	for l in _lights:
		if l.node.visible:
			sum += l.node.light_energy
	return sum


func _process(delta: float) -> void:
	_now += delta
	_thread_look.set_shader_parameter("time_now", _now)
	_follow_rockets()
	for p in _puffs:
		if p.t < p.life:
			p.t += delta
			var t: float = p.t
			var g := 1.0 - exp(-t / p.tau)
			var at: Vector3 = p.at + p.way * (p.k0 + p.k1 * g) + Vector3(0, p.rise * t, 0) + p.drift * t
			var n: MeshInstance3D = p.node
			n.transform = Transform3D(Basis.from_scale(Vector3.ONE * (p.s0 + p.s1 * g) * (1.0 + p.sg * t)), at)
			n.set_instance_shader_parameter("clock", Vector4(t, p.seed, p.turn, p.life))
			n.visible = t < p.life
	for l in _lights:
		if l.node.visible:
			l.t += delta
			# up in a moment, then down slowly, with a long dim tail
			l.node.light_energy = l.peak * minf(l.t / 0.04, 1.0) * (0.8 * exp(-l.t / 0.2) + 0.2 * exp(-l.t / 0.8))
			l.node.visible = l.t < 2.5
	for w in _warps:
		if w.t < 0.25:
			w.t += delta
			w.node.scale = Vector3.ONE * (1.5 + 45.0 * w.t)
			w.node.set_instance_shader_parameter("strength", 0.04 * maxf(1.0 - w.t / 0.25, 0.0))
			w.node.visible = w.t < 0.25
	for k in _marks:
		if k.t < MARK_TIME:
			k.t += delta
			var wide := MARK_SIZE * minf(k.t / 0.08, 1.0)
			k.node.scale = Vector3(wide, 1.0, wide)
			k.node.set_instance_shader_parameter("ember", 0.6 * exp(-k.t / 1.5))
			k.node.set_instance_shader_parameter("fade", minf((MARK_TIME - k.t) / (MARK_TIME * 0.4), 1.0))
			k.node.visible = k.t < MARK_TIME
	for i in SPARKS:
		var s: Dictionary = _flying[i]
		if s.t < s.life:
			s.t += delta
			s.vel.y -= 18.0 * delta
			s.at += s.vel * delta
			if s.t >= s.life or s.at.y < 0.05:
				s.t = s.life
				_sparks.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
				continue
			var up := Vector3.UP if absf(s.vel.normalized().y) < 0.95 else Vector3.RIGHT
			_sparks.set_instance_transform(i, Transform3D(Basis.looking_at(s.vel, up) * Basis.from_scale(Vector3(0.05, 0.05, maxf(s.vel.length() * 0.035, 0.05))), s.at))
			_sparks.set_instance_color(i, Color(1.0, 0.8, 0.5, 1.0 - s.t / s.life))
	for b in _burning:
		b.left -= delta
		var bit: Dictionary = b.bit
		if bit.left <= 0.0 or bit.vel.length() < 2.0:
			b.left = 0.0
			continue
		var to: Vector3 = bit.node.position
		while b.last.distance_to(to) >= BIT_GAP:
			b.last = b.last.move_toward(to, BIT_GAP)
			_thread(b.last, _way(-1.0, 1.0), randf_range(0.4, 0.55), 1.2, 2.2, 0.7 * maxf(b.left, 0.0) / BIT_SMOKES)
	_burning = _burning.filter(func(b): return b.left > 0.0)


## Each flying rocket gets a small flame and a light at its tail, and leaves a thin line of smoke that winds round its path.
func _follow_rockets() -> void:
	var all: Array = blasts.shots.rockets() if blasts and blasts.shots else []
	while _rockets.size() < all.size():
		var flames := []
		for i in 3:
			var f := _thing(_patch, _fire)
			f.set_instance_shader_parameter("tint", Color(_heat.sample(1.0 - i * 0.12), 0.95))
			f.set_instance_shader_parameter("tint2", Color(_heat.sample(1.0 - i * 0.12), 0.95))
			f.set_instance_shader_parameter("clock", Vector4(0.0, randf(), 1.0, 1.0))
			flames.append(f)
		var light: OmniLight3D = null
		if _rockets.size() < 6:
			light = OmniLight3D.new()
			light.light_color = Color(1.0, 0.75, 0.45)
			light.light_energy = 5.0
			light.omni_range = 9.0
			light.visible = false
			add_child(light)
		_rockets.append({"live": false, "last": Vector3.ZERO, "flown": 0.0, "flames": flames, "light": light})
	var on := blasts.real_now()
	for i in all.size():
		var r: Dictionary = all[i]
		var mine: Dictionary = _rockets[i]
		var live: bool = r.live and on
		for f: MeshInstance3D in mine.flames:
			f.visible = live
		if mine.light:
			mine.light.visible = live
		if not live:
			mine.live = false
			continue
		var along: Vector3 = r.dir
		var tail: Vector3 = r.node.global_position - along * 0.9
		if not mine.live:
			mine.live = true
			mine.last = tail
			mine.flown = 0.0
		for k in 3:
			mine.flames[k].transform = Transform3D(Basis.from_scale(Vector3.ONE * (0.6 - k * 0.12)), tail - along * k * 0.3)
		if mine.light:
			mine.light.position = tail
		var side := along.cross(Vector3.UP).normalized()
		var up := side.cross(along)
		var gap: float = mine.last.distance_to(tail)
		while gap >= TRAIL_GAP:
			mine.last = mine.last.move_toward(tail, TRAIL_GAP)
			mine.flown += TRAIL_GAP
			gap -= TRAIL_GAP
			var turn: float = mine.flown * TRAIL_TWIST
			_thread(mine.last - along * 0.4, side * cos(turn) + up * sin(turn), randf_range(0.26, 0.36), 2.3, TRAIL_LIFE, 0.85)


## One small patch of a thin line of smoke. out: the way it drifts as it hangs there. grow: how many times bigger it gets.
func _thread(at: Vector3, out: Vector3, size: float, grow: float, life: float, alpha: float) -> void:
	var turned := Basis(Quaternion(Vector3.RIGHT, out.normalized())) if out.length() > 0.01 else Basis()
	_threads.set_instance_transform(_next_thread, Transform3D(turned.scaled(Vector3.ONE * size), at))
	_threads.set_instance_color(_next_thread, Color(0.86, 0.86, 0.85, alpha))
	_threads.set_instance_custom_data(_next_thread, Color(_now, randf(), life, grow))
	_next_thread = (_next_thread + 1) % THREADS
	threads_made += 1


## Takes the oldest patch for a new puff that starts at `at` and is thrown along `way`. The caller sets how it moves:
## it goes k0 metres along `way` at once and k1 more within about `tau` seconds, climbs `rise` and slides `drift` each
## second, and is s0 across, s1 more once it has spread, growing by `sg` of that each second.
func _puff(look: ShaderMaterial, at: Vector3, way: Vector3, life: float) -> Dictionary:
	var p: Dictionary = _puffs[_next_puff]
	_next_puff = (_next_puff + 1) % PUFFS
	p.t = 0.0
	p.life = life
	p.at = at
	p.way = way
	p.k0 = 0.0
	p.k1 = 0.0
	p.tau = 0.1
	p.rise = 0.0
	p.drift = Vector3.ZERO
	p.s0 = 1.0
	p.s1 = 0.0
	p.sg = 0.0
	p.seed = randf()
	p.turn = 1.0
	p.node.material_override = look
	return p


func _colour(p: Dictionary, new: Color, old: Color, turn: float, hot := Color(0, 0, 0, 0), lamp := Color(0, 0, 0, 0), rates := Vector4(1.0, 1.0, 0.0, 0.0)) -> void:
	var n: MeshInstance3D = p.node
	p.turn = turn
	n.set_instance_shader_parameter("tint", new)
	n.set_instance_shader_parameter("tint2", old)
	n.set_instance_shader_parameter("hot", hot)
	n.set_instance_shader_parameter("lamp", lamp)
	n.set_instance_shader_parameter("rates", rates)


## A colour as the paint wants it, with how solid it is.
func _lin(c: Color, alpha: float) -> Color:
	return Color(c.srgb_to_linear(), alpha)


func _way(up_lo: float, up_hi: float) -> Vector3:
	return Vector3(randf_range(-1, 1), randf_range(up_lo, up_hi), randf_range(-1, 1)).normalized()


func _paint(code: String, noise: Texture2D, first := "") -> ShaderMaterial:
	var s := Shader.new()
	s.code = code.replace("\nvoid fragment", "\n" + first + "void fragment")
	var m := ShaderMaterial.new()
	m.shader = s
	if noise:
		m.set_shader_parameter("noise_tex", noise)
	return m


func _thing(mesh: Mesh, look: Material) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = look
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.visible = false
	add_child(n)
	return n


## Many copies of one shape drawn as one thing, each with a place, a colour and four numbers of its own.
func _many(mesh: Mesh, count: int, look: Material) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = count
	for i in count:
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
		mm.set_instance_custom_data(i, Color(-1000.0, 0.0, 1.0, 0.0))
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.material_override = look
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.custom_aabb = AABB(Vector3(-300, -20, -300), Vector3(600, 200, 600))      # its pieces are all over the arena: always draw it
	add_child(n)
	return mm
