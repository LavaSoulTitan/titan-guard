class_name MeshMaker
extends RefCounted
## Joins many boxes and tubes into ONE mesh, so a container with sixty ribs is a single thing to draw.
## Each shape's colour goes into the mesh; the paint shader in deck.gd reads it.
## A colour's alpha says how much it glows (1 = not at all, 0 = a lamp).

var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _c := PackedColorArray()
var _i := PackedInt32Array()
var at := Transform3D.IDENTITY     # where the next shapes go


func box(size: Vector3, pos: Vector3, colour: Color, tilt := Vector3.ZERO) -> void:
	var t := at * Transform3D(Basis.from_euler(tilt * PI / 180.0), pos)
	var h := size / 2.0
	for a in 3:
		for s in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[a] = s
			var u := Vector3.ZERO
			u[(a + 1) % 3] = 1.0
			_quad(t * (n * h), t.basis * (u * h), t.basis * (n.cross(u) * h), (t.basis * n).normalized(), colour)


## A tube standing up, with flat ends.
func tube(r: float, tall: float, pos: Vector3, colour: Color, tilt := Vector3.ZERO, sides := 10) -> void:
	var t := at * Transform3D(Basis.from_euler(tilt * PI / 180.0), pos)
	var up := Vector3(0, tall / 2.0, 0)
	var first := _v.size()
	for k in sides + 1:
		var d := Vector3(cos(TAU * k / sides), 0, sin(TAU * k / sides))
		for end in [-up, up, -up, up]:
			_v.append(t * (d * r + end))
			_c.append(colour)
		for n in [d, d, Vector3.DOWN, Vector3.UP]:
			_n.append((t.basis * n).normalized())
	for k in sides:
		var a := first + k * 4
		var b := a + 4
		_i.append_array([a, a + 1, b, b, a + 1, b + 1])
		if k > 0 and k < sides - 1:
			_i.append_array([first + 2, a + 2, b + 2, first + 3, b + 3, a + 3])


## A thin bar from one spot to another.
func bar(from: Vector3, to: Vector3, thick: float, colour: Color) -> void:
	var was := at
	var side := Vector3.RIGHT if absf((to - from).normalized().y) > 0.99 else Vector3.UP
	at = at * Transform3D(Basis.looking_at(to - from, side), (from + to) / 2.0)
	box(Vector3(thick, thick, from.distance_to(to)), Vector3.ZERO, colour)
	at = was


func done(material: Material) -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _v
	a[Mesh.ARRAY_NORMAL] = _n
	a[Mesh.ARRAY_COLOR] = _c
	a[Mesh.ARRAY_INDEX] = _i
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	m.surface_set_material(0, material)
	return m


func _quad(mid: Vector3, u: Vector3, v: Vector3, n: Vector3, colour: Color) -> void:
	var k := _v.size()
	for p in [mid - u - v, mid + u - v, mid + u + v, mid - u + v]:
		_v.append(p)
		_n.append(n)
		_c.append(colour)
	_i.append_array([k, k + 2, k + 1, k, k + 3, k + 2])
