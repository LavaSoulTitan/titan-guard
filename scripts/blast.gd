class_name Blasts
extends Node3D
## What a blast looks like: a fireball of rolling flames that swells and fades, a ring racing out over the floor, smoke
## that hangs, glowing bits thrown out, a burn mark, and a crate bursting into pieces. Looks only: shots.gd decides who is hurt.
## Everything is made once and reused, never made in a fight. Nothing here flashes: each part fades slowly.
##
## The EFFECTS choice (Settings.effects, a row of LEVELS) says how much of it there is. The tablet starts on LOW.
##   flames, smoke, bits: how many a blast throws out      lie: seconds wreckage stays on the floor
##   trail: a rocket's smoke trail keeps every nth puff      light: the blast lights up what is round it (never on the tablet)
##   marks: how many burn marks stay on the floor at once
##   real: blasts and rocket trails are drawn by blast_max.gd instead, as real smoke and fire. The last row, PC only.
const LEVELS := [
	{"name": "LOW", "flames": 5, "smoke": 5, "bits": 6, "lie": 2.0, "trail": 3, "light": false, "marks": 3},
	{"name": "FULL", "flames": 12, "smoke": 14, "bits": 18, "lie": 6.0, "trail": 1, "light": true, "marks": 8},
	{"name": "MAX", "real": true, "flames": 0, "smoke": 0, "bits": 18, "lie": 6.0, "trail": 1, "light": true, "marks": 8},
]
const BALL_TIME := 0.6         # seconds the bright middle of a fireball lasts
const BALL_SIZE := 1.8         # how big it gets, from its middle to its edge, metres
const RING_TIME := 0.5
const MARK_TIME := 25.0        # seconds a burn mark takes to fade
const GRAVITY := 28.0

var shots: Shots      # the rockets that MAX gives a flame and a line of smoke
var real: BlastMax    # what draws MAX; never made on the tablet
var _balls := []      # {node, left}
var _rings := []      # {node, left}
var _marks := []      # {node, left}
var _lights := []     # {node, left}
var _flames := []     # {node, vel, left, life, size}
var _smoke := []      # {node, vel, left, life, size, wait}
var _bits := []       # {node, vel, spin, left, size}
var _next := {}       # which of each to use next
var _looks := {}      # the paints a bit can have
var _trail := 0


## How many rows of LEVELS can be chosen here: the tablet never gets the last one.
static func choices() -> int:
	return LEVELS.size() - 1 if Tablet.on else LEVELS.size()


func _ready() -> void:
	if not Tablet.on:
		real = BlastMax.new()
		real.blasts = self
		add_child(real)
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 20
	ball.rings = 10
	for i in 6:
		_balls.append({"node": _thing(ball, _fire(Color("ffe08a"))), "left": 0.0})
	# flames are solid lumps that shrink away, in three colours: cheap for the tablet to draw, and never a flash
	var hot := [_fire(Color("ffc552"), false), _fire(Color("ff8f33"), false), _fire(Color("dd4e1f"), false)]
	var lump_of_fire := SphereMesh.new()
	lump_of_fire.radius = 0.5
	lump_of_fire.height = 1.0
	lump_of_fire.radial_segments = 10
	lump_of_fire.rings = 5
	for i in 48:
		_flames.append({"node": _thing(lump_of_fire, hot[i % 3]), "vel": Vector3.ZERO, "left": 0.0, "life": 1.0, "size": 1.0})
	var ring := TorusMesh.new()
	ring.inner_radius = 0.9
	ring.outer_radius = 1.0
	ring.rings = 40
	ring.ring_segments = 4
	for i in 6:
		var n := _thing(ring, _fire(Color("ffe2b0")))
		n.scale.y = 0.15
		_rings.append({"node": n, "left": 0.0})
	var disc := CylinderMesh.new()
	disc.top_radius = 1.0
	disc.bottom_radius = 1.0
	disc.height = 0.01
	disc.radial_segments = 24
	disc.rings = 0
	for i in 8:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(0.02, 0.02, 0.025, 0.0)
		m.albedo_texture = _soft()
		_marks.append({"node": _thing(disc, m), "left": 0.0})
	for i in 3:
		var l := OmniLight3D.new()
		l.light_color = Color("ffb060")
		l.omni_range = 22.0
		l.visible = false
		add_child(l)
		_lights.append({"node": l, "left": 0.0})
	var puff := SphereMesh.new()
	puff.radius = 0.5
	puff.height = 1.0
	puff.radial_segments = 8
	puff.rings = 4
	var grey := StandardMaterial3D.new()
	grey.albedo_color = Color("3b3d42")
	grey.roughness = 1.0
	var pale := grey.duplicate()
	pale.albedo_color = Color("5b5e66")
	for i in 90:
		_smoke.append({"node": _thing(puff, pale if i % 3 == 0 else grey), "vel": Vector3.ZERO, "left": 0.0, "life": 1.0, "size": 1.0, "wait": 0.0})
	var lump := BoxMesh.new()
	_looks = {"hot": _fire(Color("ff9a3d"), false), "burn": _fire(Color("ffb060"), false), "crate": _plain(Color("4d5a63")), "edge": _plain(Color("86929b"))}
	_looks.burn.emission_energy_multiplier = 4.0
	for i in 70:
		_bits.append({"node": _thing(lump, _looks.hot), "vel": Vector3.ZERO, "spin": Vector3.ZERO, "left": 0.0, "size": 0.3})


func _level() -> Dictionary:
	return LEVELS[mini(Settings.effects, choices() - 1)]


## True while blasts are drawn the MAX way.
func real_now() -> bool:
	return real != null and _level().get("real", false)


## A glowing bit of wreckage thrown out of a MAX blast, which blast_max.gd follows with smoke.
func burning_bit(at: Vector3, vel: Vector3) -> Dictionary:
	return _bit(at, vel, randf_range(0.16, 0.28), randf_range(1.6, 2.6), _looks.burn)


## A rocket blew up here. on_floor: near enough to the deck to leave a ring and a burn mark on it.
func burst(at: Vector3, on_floor: bool) -> void:
	if real_now():
		real.burst(at, on_floor)
		return
	var lv := _level()
	var b: Dictionary = _take(_balls, "balls", _balls.size())
	b.left = BALL_TIME
	b.node.position = at
	if on_floor:
		var r: Dictionary = _take(_rings, "rings", _rings.size())
		r.left = RING_TIME
		r.node.position = Vector3(at.x, 0.12, at.z)
		var k: Dictionary = _take(_marks, "marks", lv.marks)
		k.left = MARK_TIME
		k.node.position = Vector3(at.x, 0.02 + 0.004 * _next.marks, at.z)      # so two never flicker through each other
		k.node.scale = Vector3(3.2, 1.0, 3.2)
		k.node.rotation.y = randf() * TAU
		k.node.visible = true
	if lv.light and not Tablet.on:      # each extra light makes the tablet draw what it shines on again
		var l: Dictionary = _take(_lights, "lights", _lights.size())
		l.left = BALL_TIME
		l.node.position = at + Vector3(0, 1.0, 0)
	for i in lv.flames:
		var out := Vector3(randf_range(-1, 1), randf_range(-0.2, 1.0), randf_range(-1, 1)).normalized()
		var f: Dictionary = _take(_flames, "flames", _flames.size())
		f.vel = out * randf_range(3.0, 9.0) + Vector3(0, 2.0, 0)
		f.life = randf_range(0.45, 0.85)
		f.left = f.life
		f.size = randf_range(1.8, 3.4)
		f.node.position = at + out * randf_range(0.2, 1.0)
		f.node.scale = Vector3.ONE * 0.01
		f.node.visible = true
	for i in lv.smoke:
		var out := Vector3(randf_range(-1, 1), randf_range(0.0, 1.0), randf_range(-1, 1)).normalized()
		_puff(at + out * randf_range(0.5, 1.8), out * randf_range(1.0, 4.0) + Vector3(0, randf_range(1.5, 3.0), 0), randf_range(1.4, 2.6), randf_range(1.6, 2.8), randf_range(0.2, 0.45))
	for i in lv.bits:
		var out := Vector3(randf_range(-1, 1), randf_range(0.2, 1.2), randf_range(-1, 1)).normalized()
		_bit(at + out * 0.5, out * randf_range(8.0, 20.0), randf_range(0.14, 0.3), randf_range(0.5, 1.0) * minf(lv.lie, 2.5), _looks.hot)


## One puff of a rocket's smoke trail.
func trail(at: Vector3) -> void:
	if real_now():
		return      # blast_max.gd lays its own, finer line by following the rocket
	_trail += 1
	if _trail % int(_level().trail) == 0:
		_puff(at, Vector3(randf_range(-0.3, 0.3), 0.5, randf_range(-0.3, 0.3)), 0.7, 0.7)


## A hammer landed here, going `way`: sparks and bits fly on past it, and dust jumps off whatever it hit.
func thump(at: Vector3, way: Vector3) -> void:
	var lv := _level()
	for i in lv.bits / 2 + 2:
		var out := (way * 1.4 + Vector3(randf_range(-1, 1), randf_range(0.0, 1.2), randf_range(-1, 1))).normalized()
		_bit(at, out * randf_range(7.0, 18.0), randf_range(0.1, 0.22), randf_range(0.4, 0.9), _looks.burn if real_now() else _looks.hot)
	if real_now():
		real.cloud(at, Vector3.ONE * 1.6)
		real.sparks(at, way, 30)
		return
	for i in maxi(lv.smoke / 3, 2):
		_puff(at + Vector3(randf_range(-0.6, 0.6), randf_range(-0.4, 0.6), randf_range(-0.6, 0.6)), way * randf_range(1.0, 3.0) + Vector3(0, randf_range(0.5, 1.5), 0), randf_range(0.9, 1.6), randf_range(0.6, 1.1))


## A crate bursts into pieces, thrown the way the last hit was going.
func wreck(middle: Vector3, size: Vector3, push: Vector3) -> void:
	var lv := _level()
	for i in lv.bits + 4:
		var from := middle + Vector3(randf_range(-0.5, 0.5), randf_range(-0.5, 0.5), randf_range(-0.5, 0.5)) * size
		var out := (from - middle).normalized() + push * 0.8 + Vector3(0, 0.6, 0)
		_bit(from, out * randf_range(4.0, 11.0), randf_range(0.25, 0.7), lv.lie * randf_range(0.7, 1.0), _looks.crate if i % 3 else _looks.edge)
	if real_now():
		real.cloud(middle, size)
	for i in lv.smoke / 2:
		_puff(middle + Vector3(randf_range(-0.5, 0.5), 0, randf_range(-0.5, 0.5)) * size, Vector3(0, randf_range(1.0, 2.5), 0), randf_range(1.2, 2.0), randf_range(1.0, 1.8))


## How many pieces of wreckage are flying or lying about (for the tests).
func bits_out() -> int:
	return _bits.filter(func(b): return b.left > 0.0).size()


func _take(pool: Array, which: String, count: int) -> Dictionary:
	_next[which] = (_next.get(which, -1) + 1) % mini(count, pool.size())
	return pool[_next[which]]


## `wait`: seconds before it shows, so that the fire is seen first.
func _puff(at: Vector3, vel: Vector3, size: float, life: float, wait := 0.0) -> void:
	var s: Dictionary = _take(_smoke, "smoke", _smoke.size())
	s.wait = wait
	s.vel = vel
	s.left = life
	s.life = life
	s.size = size
	s.node.position = at
	s.node.scale = Vector3.ONE * 0.01
	s.node.visible = wait <= 0.0


func _bit(at: Vector3, vel: Vector3, size: float, life: float, look: Material) -> Dictionary:
	var b: Dictionary = _take(_bits, "bits", _bits.size())
	b.vel = vel
	b.spin = Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9))
	b.left = life
	b.size = size
	b.node.material_override = look
	b.node.position = at
	b.node.scale = Vector3(size, size * randf_range(0.4, 1.0), size * randf_range(0.6, 1.4))
	b.node.visible = true
	return b


func _physics_process(delta: float) -> void:
	for b in _balls:
		if b.left > 0.0:
			b.left -= delta
			var t: float = 1.0 - b.left / BALL_TIME                      # 0 to 1
			# swells fast, then drifts a little bigger while it fades from yellow through orange to a dull red
			b.node.scale = Vector3.ONE * BALL_SIZE * (1.0 - pow(1.0 - minf(t / 0.25, 1.0), 3.0)) * (1.0 + 0.25 * t)
			_tint(b.node, Color("ffe08a").lerp(Color("e2601f"), smoothstep(0.1, 0.8, t)), 1.0 - smoothstep(0.2, 1.0, t))
			b.node.visible = b.left > 0.0
	for r in _rings:
		if r.left > 0.0:
			r.left -= delta
			var t: float = 1.0 - r.left / RING_TIME
			var wide := lerpf(1.5, Tuning.BLAST_REACH + 2.0, 1.0 - pow(1.0 - t, 2.0))
			r.node.scale = Vector3(wide, 0.15, wide)
			_tint(r.node, Color("ffe2b0"), 0.7 * (1.0 - t))
			r.node.visible = r.left > 0.0
	for k in _marks:
		if k.left > 0.0:
			k.left -= delta
			k.node.material_override.albedo_color.a = 0.75 * minf(k.left / (MARK_TIME * 0.4), 1.0)
			k.node.visible = k.left > 0.0
	for l in _lights:
		if l.left > 0.0:
			l.left -= delta
			var t: float = 1.0 - l.left / BALL_TIME
			l.node.light_energy = 7.0 * minf(t / 0.12, 1.0) * (1.0 - smoothstep(0.12, 1.0, t))      # up in a moment, down slowly
			l.node.visible = l.left > 0.0
	for f in _flames:
		if f.left > 0.0:
			f.left -= delta
			f.vel *= exp(-5.0 * delta)
			f.node.position += f.vel * delta
			var t: float = 1.0 - f.left / f.life
			f.node.scale = Vector3.ONE * maxf(f.size * (1.0 - pow(1.0 - minf(t / 0.12, 1.0), 2.0)) * (1.0 - smoothstep(0.35, 1.0, t)), 0.01)
			f.node.visible = f.left > 0.0
	for s in _smoke:
		if s.wait > 0.0:
			s.wait -= delta
			s.node.visible = s.wait <= 0.0
		elif s.left > 0.0:
			s.left -= delta
			s.vel *= exp(-1.6 * delta)
			s.node.position += s.vel * delta
			var t: float = 1.0 - s.left / s.life
			s.node.scale = Vector3.ONE * maxf(s.size * minf(t / 0.15, 1.0) * (1.0 - smoothstep(0.45, 1.0, t)), 0.01)
			s.node.visible = s.left > 0.0
	for b in _bits:
		if b.left > 0.0:
			b.left -= delta
			var at: Vector3 = b.node.position
			if at.y > b.size * 0.3 or b.vel.y > 0.0:
				b.vel.y -= GRAVITY * delta
				at += b.vel * delta
				b.node.rotation += b.spin * delta
				if at.y < b.size * 0.3 and b.vel.y < 0.0:      # it meets the deck: a bounce or two, then it lies there
					at.y = b.size * 0.3
					b.vel = Vector3(b.vel.x * 0.5, -b.vel.y * 0.35 if b.vel.y < -3.0 else 0.0, b.vel.z * 0.5)
					b.spin *= 0.4
				b.node.position = at
			if b.left < 0.4:
				b.node.scale *= maxf(b.left / 0.4, 0.01) / maxf((b.left + delta) / 0.4, 0.01)
			b.node.visible = b.left > 0.0


func _tint(n: MeshInstance3D, c: Color, alpha: float) -> void:
	var m: StandardMaterial3D = n.material_override
	m.albedo_color = Color(c, alpha)
	m.emission = c


func _thing(mesh: Mesh, look: Material) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = look
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.visible = false
	add_child(n)
	return n


## Something that glows. see_through: it can fade away (each of those needs a paint of its own).
func _fire(c: Color, see_through := true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	if see_through:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = 0.5
	return m


func _plain(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.8
	return m


## A round patch that is dark in the middle and fades to nothing at its edge, for a burn mark.
func _soft() -> GradientTexture2D:
	var g := GradientTexture2D.new()
	g.gradient = Gradient.new()
	g.gradient.colors = [Color.WHITE, Color(1, 1, 1, 0.7), Color(1, 1, 1, 0)]
	g.gradient.offsets = [0.0, 0.5, 1.0]
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(1.0, 0.5)
	g.width = 64
	g.height = 64
	return g
