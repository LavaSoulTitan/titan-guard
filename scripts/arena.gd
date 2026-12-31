class_name Arena
extends Node3D
## The STEEL DECK arena: a flat deck, a wall round the edge and containers, barriers and crates for cover.
## This file says where everything is, how big it is and what stops a shot; deck.gd draws it.
## Every piece of cover has a twin on the opposite side, so neither player has an advantage.
## Crates break (hurt): they are gone until the next round (restore), with their shadow and the room they took.
##
## Cover between a player's camera and their own mech turns see-through, but only on that
## player's half of the screen. Each piece therefore has a solid and a ghost picture, and
## each camera only shows the picture layers that belong to its player (see layers below).

signal broke(middle: Vector3, size: Vector3, push: Vector3)      # a crate was smashed; push is the way the last hit went

const HALF := Vector2(36.0, 42.0)      # half the size of the floor (x, z)
const SPAWNS := [Vector3(0, 0, 32), Vector3(0, 0, -32)]
const WORLD_LAYER := 1                 # physics layers
const MECH_LAYER := 2
const FENCE_LAYER := 4                 # keeps mechs on the deck above the wall; shots fly over it, out to sea
const HIT_LAYER := 8                   # parts of a mech that stop shots but not other mechs (Tanker's tracks)
const WALL_HIGH := 3.5

var cover: Array = []                  # [middle of its base, size] of every piece of cover
var grid := AStarGrid2D.new()          # where a mech can walk, for the computer opponents
var _lanes := {}                       # -1 and 1: the same grid, but one side of the arena costs more to cross
var hide_spots: Array = []             # places next to cover tall enough to hide behind

var posts: Array = []                  # open places all over the deck that an opponent can fight from

var _crates := {}     # body -> {health, at (middle of its base), size} for every crate, broken or not
var _gone: Array = [] # the crates that are broken now
var _shadows: Node    # the tablet's flat shadows, made again when a crate goes or comes back

var _solid := {}      # body -> its solid picture
var _ghost := {}      # body -> its see-through picture
var _joined: Array = []     # the tablet's one picture of every piece, for each player
var _was := {}        # player -> the bodies that were see-through last time


## Picture layers: 1 = everyone; 2 and 3 = player 1 solid / ghost; 4 and 5 = player 2.
static func solid_bit(pid: int) -> int:
	return 1 << (1 + pid * 2)
static func ghost_bit(pid: int) -> int:
	return 1 << (2 + pid * 2)
static func camera_mask(pid: int) -> int:
	return 1 | solid_bit(pid) | ghost_bit(pid)


## [what it is, where, size, colours of it, colours of its twin]. The twin is placed turned half
## way round the middle. Containers have one colour for each one in the pile.
const PIECES := [
	["containers", Vector3(-14, 0, -8), Vector3(3.6, 7.4, 9), ["b9472a", "8b949c"], ["2a6c9a", "d3a02c"]],   # two high: blocks shots
	["containers", Vector3(17, 0, -20), Vector3(9, 3.7, 3.6), ["4d8060"], ["d3a02c"]],
	["containers", Vector3(-25, 0, 19), Vector3(3.6, 3.7, 9), ["2a6c9a"], ["b9472a"]],
	["barrier", Vector3(8, 0, -3), Vector3(6, 2, 1.2), [], []],           # low: fire over it or jump it
	["barrier", Vector3(-5, 0, 8.5), Vector3(5, 2, 1.2), [], []],
	["containers", Vector3(0, 0, 21), Vector3(7, 3.7, 2.4), ["8b949c"], ["4d8060"]],      # hides the two start spots
	["crate", Vector3(11.6, 0, 9), Vector3(1.2, 1.9, 2.2), [], []],       # against the side of the tall pile
	["crate", Vector3(-22, 0, 5), Vector3(2.4, 2.4, 2.4), [], []],
]


func _ready() -> void:
	_floor()
	Deck.light(self)
	Deck.surroundings(self)
	for s in [-1.0, 1.0]:
		for i in 6:
			_wall(Vector3(-30.0 + i * 12.0, 0, s * (HALF.y + 0.5)), Vector3(12, WALL_HIGH, 1))
		for i in 7:
			_wall(Vector3(s * (HALF.x + 0.5), 0, -36.0 + i * 12.0), Vector3(1, WALL_HIGH, 12))
		_fence(Vector3(0, 0, s * (HALF.y + 0.5)), Vector3(HALF.x * 2.0 + 2.0, 30, 1))
		_fence(Vector3(s * (HALF.x + 0.5), 0, 0), Vector3(1, 30, HALF.y * 2.0 + 2.0))
	for c in PIECES:
		for twin in 2:
			var at: Vector3 = c[1] if twin == 0 else Vector3(-c[1].x, 0, -c[1].z)
			var colours: Array = c[3 + twin].map(func(x): return Color(x))
			var body := _block(at, c[2], Deck.cover(c[0], c[2], colours))
			cover.append([at, c[2]])
			if c[0] == "crate":
				_crates[body] = {"health": Tuning.CRATE_HEALTH, "at": at, "size": c[2]}
	if Tablet.on:
		_shadows = Tablet.flat_shadows(self)
		_joined = Tablet.join_arena(self, _solid)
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
			for c in cover:
				if c[1].y >= 3.5 and _beside(p, c):
					tall[id] = true
			grid.set_point_solid(id, _shut(id))
	for x in range(2, grid.region.size.x - 2, 3):
		for z in range(2, grid.region.size.y - 2, 3):
			if not grid.is_point_solid(Vector2i(x, z)):
				var p := grid.get_point_position(Vector2i(x, z))
				posts.append(Vector3(p.x, 0, p.y))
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


## True if a mech's middle would be too close to this piece of cover.
func _beside(p: Vector2, c: Array) -> bool:
	var reach: Vector2 = Vector2(c[1].x, c[1].z) / 2.0 + Vector2(KEEP_OFF, KEEP_OFF)
	return absf(p.x - c[0].x) < reach.x and absf(p.y - c[0].z) < reach.y


## True if a mech can't stand on this square: it is at the edge, or cover that still stands is in the way.
func _shut(id: Vector2i) -> bool:
	if id.x == 0 or id.y == 0 or id.x == grid.region.size.x - 1 or id.y == grid.region.size.y - 1:
		return true
	var p := grid.get_point_position(id)
	return standing().any(func(c): return _beside(p, c))


# ---------- crates that break ----------

## Every piece of cover that is still there: [middle of its base, size].
func standing() -> Array:
	var lost := _gone.map(func(b): return _crates[b].at)
	return cover.filter(func(c): return not c[0] in lost)


## The crates that still stand: [body, its middle, size].
func crates() -> Array:
	var out := []
	for b in _crates:
		if not b in _gone:
			out.append([b, b.position, _crates[b].size])
	return out


## A shot or a blast landed on something. Only a crate minds. `push` is the way the hit was going.
func hurt(body: Object, damage: float, push: Vector3) -> void:
	if not body in _crates or body in _gone:
		return
	_crates[body].health -= damage
	if _crates[body].health <= 0.0:
		_gone.append(body)
		_set_crate(body, false)
		broke.emit(body.position, _crates[body].size, push)


## A new round: every crate is back.
func restore() -> void:
	var back := _gone.duplicate()
	_gone.clear()
	for b in _crates:
		_crates[b].health = Tuning.CRATE_HEALTH
	for b in back:
		_set_crate(b, true)


## Take a crate out of the game or put it back: what stops shots and mechs, its picture, its shadow on the tablet
## and the squares the computer's mechs may walk on.
func _set_crate(body: StaticBody3D, there: bool) -> void:
	body.collision_layer = WORLD_LAYER if there else 0
	_solid[body].visible = there
	_ghost[body].visible = there
	var was := _was.duplicate()
	_was.clear()
	for pid in was:
		set_ghosts(pid, was[pid])
	if _shadows:
		_shadows.free()
		_shadows = Tablet.flat_shadows(self)
	var c := [_crates[body].at, _crates[body].size]
	for x in grid.region.size.x:
		for z in grid.region.size.y:
			var id := Vector2i(x, z)
			if _beside(grid.get_point_position(id), c):
				var shut := _shut(id)
				for g: AStarGrid2D in [grid, _lanes[-1], _lanes[1]]:
					g.set_point_solid(id, shut)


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
	if _was.get(pid) == bodies:
		return
	_was[pid] = bodies
	if _joined:
		Tablet.hide_pieces(_joined[pid], _solid.keys(), bodies + _gone)
	for b in _solid:
		var hidden: bool = b in bodies
		_solid[b].set_layer_mask_value(2 + pid * 2, not hidden)
		_ghost[b].set_layer_mask_value(3 + pid * 2, hidden)


## Something solid: it stops mechs and shots. `picture` is drawn round its middle.
func _block(at: Vector3, size: Vector3, picture: Mesh) -> StaticBody3D:
	var body := _body(at + Vector3(0, size.y / 2.0, 0), size, WORLD_LAYER)
	var solid := MeshInstance3D.new()
	solid.mesh = picture
	solid.layers = solid_bit(0) | solid_bit(1)
	body.add_child(solid)
	var ghost := MeshInstance3D.new()
	ghost.mesh = BoxMesh.new()
	ghost.mesh.size = size
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.72, 0.80, 0.86, 0.11)      # pale, so it doesn't change the mech's colours
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ghost.material_override = m
	ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ghost.layers = 0
	body.add_child(ghost)
	_solid[body] = solid
	_ghost[body] = ghost
	return body


func _wall(at: Vector3, size: Vector3) -> void:
	_block(at, size, Deck.wall(size))


## Nothing to see: it stops a mech that jumps from a crate from leaving the deck.
func _fence(at: Vector3, size: Vector3) -> void:
	_body(at + Vector3(0, size.y / 2.0, 0), size, FENCE_LAYER)


func _body(middle: Vector3, size: Vector3, layer: int) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = layer
	body.collision_mask = 0
	body.position = middle
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	body.add_child(shape)
	add_child(body)
	return body


## The deck: 3 m of steel, flat on top. Past its edge is only the sea.
func _floor() -> void:
	var size := Vector3(HALF.x * 2.0 + 3.0, 3, HALF.y * 2.0 + 3.0)
	var picture := MeshInstance3D.new()
	picture.mesh = BoxMesh.new()
	picture.mesh.size = size
	picture.material_override = Deck.floor_paint()
	picture.name = "Floor"
	_body(Vector3(0, -1.5, 0), size, WORLD_LAYER).add_child(picture)
