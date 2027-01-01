class_name Tablet
extends RefCounted
## What is different on the Fire tablet: simpler light, a smaller 3D picture and touch controls.
## The rules, speeds and sizes of the game are the same as on the PC.
## To try the tablet version on a PC: godot --path . --rendering-method gl_compatibility -- --tablet
##
## NEVER turn on msaa_3d here together with a scale below 1: on this tablet's graphics chip (Mali) Godot 4.7.2
## then uses up more memory every frame until Android closes the game (godotengine/godot issues 124258, 126228).

## The PICTURE choice: how much of the screen's own sharpness the 3D is drawn at.
const PICTURES := [
	{"name": "FAST", "scale": 0.45},
	{"name": "MEDIUM", "scale": 0.6},
	{"name": "SHARP", "scale": 0.8},
]

static var on := OS.has_feature("mobile") or "--tablet" in OS.get_cmdline_user_args()


static func start(root: Window) -> void:
	if on:
		root.msaa_3d = Viewport.MSAA_DISABLED     # one player's 3D is drawn straight into it


## One player's 3D view. Its health bars and crosshair stay at full sharpness.
static func set_view(v: Viewport) -> void:
	if on:
		v.msaa_3d = Viewport.MSAA_DISABLED
		v.scaling_3d_scale = PICTURES[Settings.picture].scale
		v.mesh_lod_threshold = 3.0          # simpler mechs in the distance


## No real shadows: they make the tablet draw everything two or three times. flat_shadows() and
## blob() stand in for them.
static func set_sun(sun: DirectionalLight3D) -> void:
	if on:
		sun.shadow_enabled = false


static func set_sky(env: Environment) -> void:
	if on:
		env.ssao_enabled = false
		env.glow_enabled = false
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color("a9bccb")
		env.ambient_light_energy = 1.5
		env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED


# ---------- shadows ----------

const SUN := Vector2(-0.878, -0.549)      # how far a shadow reaches (x, z) for each metre of height; see Deck.light

## The shadows of the cover and the wall, worked out once and laid on the deck as one flat shape.
static func flat_shadows(arena: Arena) -> Node:
	var boxes: Array = arena.standing().duplicate()
	var h := arena.half
	for s in [-1.0, 1.0]:
		boxes.append([Vector3(0, 0, s * (h.y + 0.5)), Vector3(h.x * 2.0 + 2.0, Arena.WALL_HIGH, 1)])
		boxes.append([Vector3(s * (h.x + 0.5), 0, 0), Vector3(1, Arena.WALL_HIGH, h.y * 2.0 + 2.0)])
	var deck := PackedVector2Array([-h, Vector2(h.x, -h.y), h, Vector2(-h.x, h.y)])
	var shapes: Array = []
	for b in boxes:
		var at := Vector2(b[0].x, b[0].z)
		var half := Vector2(b[1].x, b[1].z) / 2.0
		var points := PackedVector2Array()
		for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			points.append(at + c * half)
			points.append(at + c * half + SUN * b[1].y)
		var shape := Geometry2D.convex_hull(points)
		shape.remove_at(shape.size() - 1)
		for cut in Geometry2D.intersect_polygons(shape, deck):
			# join it to every shape it touches, so no spot is darkened twice
			var i := 0
			while i < shapes.size():
				var both := Geometry2D.merge_polygons(shapes[i], cut)
				if both.size() == 1:
					cut = both[0]
					shapes.remove_at(i)
					i = 0
				else:
					i += 1
			shapes.append(cut)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for shape: PackedVector2Array in shapes:
		var order := Geometry2D.triangulate_polygon(shape)
		for k in order:
			st.add_vertex(Vector3(shape[k].x, 0.03, shape[k].y))
	var n := MeshInstance3D.new()
	n.mesh = st.commit()
	n.material_override = _shade("ALPHA = 0.5;")
	arena.add_child(n)
	return n


## A soft round shadow under a mech.
static func blob() -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = PlaneMesh.new()
	n.mesh.size = Vector2(5.0, 5.0)
	n.material_override = _shade("ALPHA = 0.6 * smoothstep(1.0, 0.3, length(UV - 0.5) * 2.0);")
	return n


static func _shade(alpha: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = "shader_type spatial;\nrender_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;\n" \
		+ "void fragment() { ALBEDO = vec3(0.005, 0.012, 0.03); " + alpha + " }"
	return m


# ---------- cheap paint ----------

## Light is worked out at the corners, not for every dot: on flat plates it looks the same.
const PAINT := """shader_type spatial;
render_mode vertex_lighting, specular_disabled;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform vec3 body : source_color = vec3(1.0);
uniform float glow = 0.0;
uniform float grain = 0.16;
uniform bool mech = false;
uniform int hidden_low = 0;       // the arena: which pieces are see-through now, one bit each
uniform int hidden_high = 0;
uniform int hidden_more = 0;      // a big arena has more than 60 pieces
varying vec2 at;
varying vec3 c;
void vertex() {
	vec3 w = mech ? VERTEX : (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 b = abs(NORMAL);
	at = (b.y > b.x && b.y > b.z ? w.xz : (b.x > b.z ? w.zy : w.xy)) * grain;
	c = pow(COLOR.rgb, vec3(1.8)) + 0.015;
	int id = int(UV.x + 0.5);
	if (id > 0 && ((id <= 30 ? hidden_low >> (id - 1) : id <= 60 ? hidden_high >> (id - 31) : hidden_more >> (id - 61)) & 1) == 1) { VERTEX = vec3(0.0); }
	if (mech) { c = mix(c, mix(body, vec3(1.0), glow), 1.0 - COLOR.a); }
}
void fragment() {
	float v = texture(noise, at).r;
	ALBEDO = c * (1.0 - 0.19 * smoothstep(0.3, 0.75, v));
	EMISSION = mech ? vec3(0.0) : c * (1.0 - COLOR.a) * 3.0;
}"""

const FLOOR := """shader_type spatial;
render_mode vertex_lighting, specular_disabled;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform vec2 half_size;
uniform vec3 ring;
varying vec2 w;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz; }
float line(float d, float t) { return 1.0 - smoothstep(t, t + fwidth(d) * 1.3, abs(d)); }
void fragment() {
	vec2 c = w / 6.0;
	vec2 f = abs(fract(c) - 0.5);
	vec2 aa = fwidth(c);
	vec2 l = smoothstep(vec2(0.4945) - aa * 1.3, vec2(0.4945), f);
	float t = 1.0 - 0.25 * smoothstep(0.3, 0.8, texture(noise, w * 0.045).r) - 0.25 * smoothstep(0.3, 0.8, texture(noise, w * 0.19).r);
	vec3 a = vec3(0.125, 0.160, 0.185) * mix(0.62, 1.2, t);
	float r = length(w - ring.xy);
	float e = max(abs(w.x) - half_size.x, abs(w.y) - half_size.y) + 5.0;
	vec3 yellow = vec3(0.75, 0.42, 0.026) * mix(0.5, 1.1, t);
	a = mix(a, yellow, max(line(r - ring.z, 0.18), line(e, 0.16)) * 0.85);
	float s = (w.x + w.y) * 0.28;
	float stripe = smoothstep(0.0, fwidth(s) * 1.3 + 0.01, abs(fract(s) - 0.5) - 0.25);
	a = mix(a, mix(vec3(0.02), yellow, stripe), step(0.6, e) * step(e, 2.4) * 0.8);
	a = mix(a, vec3(0.6) * t, line(w.y, 0.12) * step(ring.z, r) * step(e, 0.0) * 0.6);
	ALBEDO = a * (1.0 - max(l.x, l.y) * 0.6);
}"""

const SEA := """shader_type spatial;
render_mode unshaded;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
varying vec2 w;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz; }
void fragment() {
	float h = texture(noise, w * 0.0060 + TIME * vec2(0.0030, 0.0012)).r * 0.7
		+ texture(noise, w * vec2(0.021, 0.029) - TIME * vec2(0.0022, 0.0060)).r * 0.3;
	ALBEDO = mix(vec3(0.02, 0.10, 0.17), vec3(0.16, 0.30, 0.40), smoothstep(0.3, 0.75, h));
}"""


const SKY := """shader_type sky;
uniform sampler2D noise : repeat_enable, filter_linear;
void sky() {
	float y = EYEDIR.y;
	vec3 c = mix(vec3(0.49, 0.65, 0.77), vec3(0.02, 0.13, 0.40), pow(max(y, 0.0), 0.55));
	vec2 q = EYEDIR.xz / (max(y, 0.0) + 0.12);
	float n = texture(noise, q * 0.045).r * 0.65 + texture(noise, q * 0.13).r * 0.35;
	c = mix(c, mix(vec3(0.95, 0.92, 0.86), vec3(0.62, 0.68, 0.76), smoothstep(0.62, 0.85, n)), smoothstep(0.50, 0.68, n) * smoothstep(0.01, 0.10, y) * 0.92);
	COLOR = mix(c, vec3(0.44, 0.60, 0.71), smoothstep(0.02, -0.03, y));
}"""


# ---------- the arena as one thing to draw ----------

## Every piece of cover and wall in one mesh, once for each player. Each corner knows the number of its piece
## (UV.x, from 1), so the shader can leave out the pieces that are see-through for that player.
static func join_arena(arena: Arena, solid: Dictionary) -> Array:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var index := PackedInt32Array()
	var id := 0
	for body: Node3D in solid:
		id += 1
		var a: Array = solid[body].mesh.surface_get_arrays(0)
		var first := v.size()
		for p in a[Mesh.ARRAY_VERTEX]:
			v.append(p + body.position)      # no piece is turned
			uv.append(Vector2(id, 0))
		n.append_array(a[Mesh.ARRAY_NORMAL])
		c.append_array(a[Mesh.ARRAY_COLOR])
		for i in a[Mesh.ARRAY_INDEX]:
			index.append(first + i)
		solid[body].mesh = null
	var all := []
	all.resize(Mesh.ARRAY_MAX)
	all[Mesh.ARRAY_VERTEX] = v
	all[Mesh.ARRAY_NORMAL] = n
	all[Mesh.ARRAY_COLOR] = c
	all[Mesh.ARRAY_TEX_UV] = uv
	all[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all)
	var out := []
	for pid in 2:
		var m := MeshInstance3D.new()
		m.name = "Cover%d" % pid
		m.mesh = mesh
		m.material_override = paint()
		m.layers = Arena.solid_bit(pid)
		arena.add_child(m)
		out.append(m)
	return out


static func hide_pieces(all: MeshInstance3D, pieces: Array, hidden: Array) -> void:
	var low := 0
	var high := 0
	var more := 0
	for b in hidden:
		var i := pieces.find(b)
		if i >= 60:
			more |= 1 << (i - 60)
		elif i >= 30:
			high |= 1 << (i - 30)
		elif i >= 0:
			low |= 1 << i
	all.material_override.set_shader_parameter("hidden_low", low)
	all.material_override.set_shader_parameter("hidden_high", high)
	all.material_override.set_shader_parameter("hidden_more", more)


static func paint() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = PAINT
	m.set_shader_parameter("noise", Deck.noise())
	return m


# ---------- cheap mechs ----------

static var _joined := {}        # what a stiff piece is made of -> its one mesh, shared by every mech

## Joins everything on one stiff piece of a mech into one mesh with one paint. That is about 13 things to
## draw for a mech instead of 31, with simpler versions for when it is far away.
static func lighten(model: Node3D, own: Material) -> ShaderMaterial:
	var mat := paint()
	mat.set_shader_parameter("mech", true)
	mat.set_shader_parameter("body", own.albedo_color)
	mat.set_shader_parameter("grain", 14.0)
	var pieces := {}            # the node that turns -> [[mesh, where, look of each surface]]
	for m: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var joint: Node3D = m
		# the parts of the gun and its post don't move on their own
		if m.material_override:
			joint = m.get_parent()
		if not joint in pieces:
			pieces[joint] = []
		pieces[joint].append(m)
	for joint: Node3D in pieces:
		# each kind of mech has its own pieces, though their names can be the same
		var key: String = model.get_script().resource_path + ":" + (str(model.get_path_to(joint)) if joint.name.is_valid_identifier() else str(joint.get_index()))
		if not key in _joined:
			_joined[key] = _join(joint, pieces[joint], own)
		for m: MeshInstance3D in pieces[joint]:
			if m == joint:
				m.mesh = null          # forgets the old paint as well
			else:
				m.queue_free()
		var n: MeshInstance3D = joint if joint is MeshInstance3D else MeshInstance3D.new()
		if n != joint:
			joint.add_child(n)
		n.mesh = _joined[key]
		n.material_override = mat
	return mat


## The colour goes into the mesh. Alpha 0 means "this mech's own paint", which the shader fills in.
static func _join(joint: Node3D, parts: Array, own: Material) -> Mesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var index := PackedInt32Array()
	for m: MeshInstance3D in parts:
		var t := Transform3D.IDENTITY if m == joint else m.transform
		for s in m.mesh.get_surface_count():
			var look: Material = m.material_override if m.material_override else m.get_active_material(s)
			var colour := Color.WHITE
			if look == own:
				colour.a = 0.0
			elif look is BaseMaterial3D:
				colour = Color(look.albedo_color, 1.0)
			var a: Array = m.mesh.surface_get_arrays(s)
			var first := v.size()
			for i in a[Mesh.ARRAY_VERTEX].size():
				v.append(t * a[Mesh.ARRAY_VERTEX][i])
				n.append((t.basis * a[Mesh.ARRAY_NORMAL][i]).normalized())
				c.append(colour)
			for i in a[Mesh.ARRAY_INDEX]:
				index.append(first + i)
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = v
	out[Mesh.ARRAY_NORMAL] = n
	out[Mesh.ARRAY_COLOR] = c
	out[Mesh.ARRAY_INDEX] = index
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, out)
	im.generate_lods(25.0, 60.0, [])
	return im.get_mesh()
