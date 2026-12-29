class_name Arena
extends Node3D
## The test arena: a flat floor, a wall round the edge and plain blocks for cover.
## Every piece of cover has a twin on the opposite side, so neither player has an advantage.
##
## Cover between a player's camera and their own mech turns see-through, but only on that
## player's half of the screen. Each piece therefore has a solid and a ghost picture, and
## each camera only shows the picture layers that belong to its player (see layers below).

const HALF := Vector2(36.0, 42.0)      # half the size of the floor (x, z)
const SPAWNS := [Vector3(0, 0, 32), Vector3(0, 0, -32)]
const WORLD_LAYER := 1                 # physics layers
const MECH_LAYER := 2

var cover: Array = []                  # [middle of its base, size] of every piece of cover
var grid := AStarGrid2D.new()          # where a mech can walk, for the computer opponents
var _lanes := {}                       # -1 and 1: the same grid, but one side of the arena costs more to cross
var hide_spots: Array = []             # places next to cover tall enough to hide behind

var _solid := {}      # body -> its solid picture
var _ghost := {}      # body -> its see-through picture
var _mats := {}


## Picture layers: 1 = everyone; 2 and 3 = player 1 solid / ghost; 4 and 5 = player 2.
static func solid_bit(pid: int) -> int:
	return 1 << (1 + pid * 2)
static func ghost_bit(pid: int) -> int:
	return 1 << (2 + pid * 2)
static func camera_mask(pid: int) -> int:
	return 1 | solid_bit(pid) | ghost_bit(pid)


func _ready() -> void:
	_floor()
	_light()
	var wall := Color("59606b")
	for s in [-1.0, 1.0]:
		for i in 6:
			_block(Vector3(-30.0 + i * 12.0, 0, s * (HALF.y + 0.5)), Vector3(12, 6, 1), wall)
		for i in 7:
			_block(Vector3(s * (HALF.x + 0.5), 0, -36.0 + i * 12.0), Vector3(1, 6, 12), wall)
	# [where, size, colour]; each one is also placed turned half way round the middle
	var container := Color("8a6f5c")
	var barrier := Color("9b978c")
	var crate := Color("66757f")
	for c in [
		[Vector3(-14, 0, -8), Vector3(3.6, 7.4, 9), container],     # two containers high: blocks shots
		[Vector3(17, 0, -20), Vector3(9, 3.7, 3.6), container],
		[Vector3(-25, 0, 19), Vector3(3.6, 3.7, 9), container],
		[Vector3(8, 0, -3), Vector3(6, 2, 1.2), barrier],           # low: fire over it or jump it
		[Vector3(-5, 0, 8.5), Vector3(5, 2, 1.2), barrier],
		[Vector3(0, 0, 21), Vector3(7, 3.7, 2.4), container],       # hides the two start spots
		[Vector3(13, 0, 9), Vector3(4, 1.9, 2.2), crate],
		[Vector3(-22, 0, 5), Vector3(2.4, 2.4, 2.4), crate],
	]:
		for at: Vector3 in [c[0], Vector3(-c[0].x, 0, -c[0].z)]:
			_block(at, c[1], c[2])
			cover.append([at, c[1]])
	_make_grid()


# ---------- finding a way round the cover (computer opponents) ----------

const CELL := 2.0          # the floor is cut into squares this big
const KEEP_OFF := 1.7      # how far a mech's middle stays from cover (it is 1.3 m wide each way)

func _make_grid() -> void:
	grid.region = Rect2i(0, 0, int(HALF.x * 2.0 / CELL), int(HALF.y * 2.0 / CELL))
	grid.cell_size = Vector2(CELL, CELL)
	grid.offset = Vector2(-HALF.x, -HALF.y) + Vector2(CELL, CELL) / 2.0
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	var tall := {}
	for x in grid.region.size.x:
		for z in grid.region.size.y:
			var id := Vector2i(x, z)
			var p := grid.get_point_position(id)
			var shut := x == 0 or z == 0 or x == grid.region.size.x - 1 or z == grid.region.size.y - 1
			for c in cover:
				var reach: Vector2 = Vector2(c[1].x, c[1].z) / 2.0 + Vector2(KEEP_OFF, KEEP_OFF)
				if absf(p.x - c[0].x) < reach.x and absf(p.y - c[0].z) < reach.y:
					shut = true
					if c[1].y >= 3.5:
						tall[id] = true
			grid.set_point_solid(id, shut)
	# Two more copies for opponents told to come round the left or the right side of the arena,
	# so a group doesn't all take the same shortest way to the player.
	for lane in [-1, 1]:
		var g := AStarGrid2D.new()
		g.region = grid.region
		g.cell_size = grid.cell_size
		g.offset = grid.offset
		g.diagonal_mode = grid.diagonal_mode
		g.update()
		for x in g.region.size.x:
			for z in g.region.size.y:
				var id := Vector2i(x, z)
				g.set_point_solid(id, grid.is_point_solid(id))
				if g.get_point_position(id).x * lane < 6.0:
					g.set_point_weight_scale(id, 3.0)
		_lanes[lane] = g
	for id: Vector2i in tall:
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = id + d
			if grid.is_in_boundsv(n) and not grid.is_point_solid(n):
				var p := grid.get_point_position(n)
				var spot := Vector3(p.x, 0, p.y)
				if not spot in hide_spots:
					hide_spots.append(spot)


func cell_of(at: Vector3) -> Vector2i:
	var c := Vector2i(((Vector2(at.x, at.z) - grid.offset) / CELL).round())
	return c.clamp(Vector2i.ZERO, grid.region.size - Vector2i.ONE)


## The nearest square a mech can stand on.
func free_cell(at: Vector3) -> Vector2i:
	var c := cell_of(at)
	if not grid.is_point_solid(c):
		return c
	var best := c
	var best_d := INF
	for x in range(c.x - 4, c.x + 5):
		for z in range(c.y - 4, c.y + 5):
			var n := Vector2i(x, z)
			if grid.is_in_boundsv(n) and not grid.is_point_solid(n):
				var p := grid.get_point_position(n)
				var d := Vector2(at.x, at.z).distance_squared_to(p)
				if d < best_d:
					best_d = d
					best = n
	return best


## A way to walk from one spot to another, round the cover. Empty if there is none.
## lane: -1 or 1 prefers that side of the arena (x below or above 0); 0 is the shortest way.
func path(from: Vector3, to: Vector3, lane := 0) -> PackedVector3Array:
	var out := PackedVector3Array()
	var g: AStarGrid2D = _lanes.get(lane, grid)
	for p in g.get_point_path(free_cell(from), free_cell(to)):
		out.append(Vector3(p.x, 0, p.y))
	return out


## Show the pieces in `bodies` see-through to player `pid`, and everything else solid.
func set_ghosts(pid: int, bodies: Array) -> void:
	for b in _solid:
		var hidden: bool = b in bodies
		_solid[b].set_layer_mask_value(2 + pid * 2, not hidden)
		_ghost[b].set_layer_mask_value(3 + pid * 2, hidden)


func _block(at: Vector3, size: Vector3, colour: Color) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = WORLD_LAYER
	body.collision_mask = 0
	body.position = at + Vector3(0, size.y / 2.0, 0)
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	body.add_child(shape)
	var mesh := BoxMesh.new()
	mesh.size = size
	var solid := MeshInstance3D.new()
	solid.mesh = mesh
	solid.material_override = _mat(colour)
	solid.layers = solid_bit(0) | solid_bit(1)
	body.add_child(solid)
	var ghost := MeshInstance3D.new()
	ghost.mesh = mesh
	ghost.material_override = _mat(Color(colour, 0.22))
	ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ghost.layers = 0
	body.add_child(ghost)
	add_child(body)
	_solid[body] = solid
	_ghost[body] = ghost


func _mat(c: Color) -> StandardMaterial3D:
	if not _mats.has(c):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = 0.8
		if c.a < 1.0:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mats[c] = m
	return _mats[c]


## A flat floor with a thin grid, so speed and distance are easy to see.
func _floor() -> void:
	var body := StaticBody3D.new()
	body.collision_layer = WORLD_LAYER
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	body.add_child(shape)
	var sh := Shader.new()
	sh.code = """shader_type spatial;
varying vec3 w;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 c = w.xz / 6.0;
	vec2 f = 0.5 - abs(fract(c) - 0.5);
	vec2 aa = fwidth(c);
	vec2 l = 1.0 - smoothstep(vec2(0.006), vec2(0.006) + aa * 1.2, f);
	ALBEDO = mix(vec3(0.20, 0.22, 0.25), vec3(0.11, 0.12, 0.14), max(l.x, l.y));
	ROUGHNESS = 0.85;
}"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	var plane := MeshInstance3D.new()
	plane.mesh = PlaneMesh.new()
	plane.mesh.size = Vector2(400, 400)
	plane.material_override = mat
	body.add_child(plane)
	add_child(body)


func _light() -> void:
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color("4a6f9c")
	sky.sky_horizon_color = Color("c9cdd2")
	sky.ground_bottom_color = Color("4a4f58")
	sky.ground_horizon_color = Color("b4b8bd")
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.ssao_enabled = true
	env.glow_enabled = true
	env.glow_hdr_threshold = 1.2
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 55, 0)
	sun.light_energy = 1.3
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 120.0
	add_child(sun)
