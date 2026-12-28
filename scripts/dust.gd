class_name Dust
extends Node3D
## Lumps of dust thrown out along the floor when a mech takes off or lands. Reused, never made in a fight.

const LIFE := 0.5

var _bits := []      # {node, vel, left, size}
var _next := 0


func _ready() -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("9a9fa8")
	m.roughness = 1.0
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE
	for i in 64:
		var n := MeshInstance3D.new()
		n.mesh = mesh
		n.material_override = m
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.visible = false
		add_child(n)
		_bits.append({"node": n, "vel": Vector3.ZERO, "left": 0.0, "size": 0.5})


## strength: 0 to 1
func burst(at: Vector3, strength: float) -> void:
	var count := int(lerpf(6.0, 16.0, strength))
	for i in count:
		var b: Dictionary = _bits[_next]
		_next = (_next + 1) % _bits.size()
		var a := TAU * (i + randf() * 0.6) / count
		var out := Vector3(cos(a), 0, sin(a))
		b.vel = out * randf_range(6.0, 11.0) * lerpf(0.5, 1.0, strength) + Vector3(0, randf_range(1.0, 3.5), 0)
		b.left = LIFE * randf_range(0.6, 1.0)
		b.size = randf_range(0.35, 0.8) * lerpf(0.6, 1.0, strength)
		b.node.position = at + out * 1.2 + Vector3(0, 0.2, 0)
		b.node.rotation = Vector3(randf(), randf(), randf()) * TAU
		b.node.visible = true


func _physics_process(delta: float) -> void:
	for b in _bits:
		if b.left <= 0.0:
			continue
		b.left -= delta
		b.vel *= exp(-4.0 * delta)
		b.node.position += b.vel * delta
		b.node.scale = Vector3.ONE * maxf(b.size * b.left / LIFE, 0.01)
		b.node.visible = b.left > 0.0
