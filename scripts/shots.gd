class_name Shots
extends Node3D
## All the bullets. Each flies one straight line from the gun barrel, in full 3D, and stops
## at the first thing in its way. Bullets and sparks are reused, never made during a fight.

signal made_sound(what: String, at: Vector3, strength: float)

const COUNT := 80

var _shots := []        # {node, live, vel, left, by}
var _sparks := []       # {node, left}


func _ready() -> void:
	for i in COUNT:
		var n := _glow(Vector3(0.22, 0.22, 1.6))
		_shots.append({"node": n, "live": false, "vel": Vector3.ZERO, "left": 0.0, "by": null})
	for i in 32:
		_sparks.append({"node": _glow(Vector3.ONE * 0.7), "left": 0.0})


func clear() -> void:
	for s in _shots:
		s.live = false
		s.node.visible = false


func live_count() -> int:
	return _shots.filter(func(s): return s.live).size()


func fire(by: Mech, pivot: Vector3, muzzle: Vector3, at: Vector3) -> void:
	var hit := _ray(pivot, muzzle, by)
	if hit:
		_land(hit, by)
		return
	for s in _shots:
		if s.live:
			continue
		var dir := (at - muzzle).normalized()
		if dir.dot(muzzle - pivot) <= 0.0:       # aiming closer than the end of the barrel
			dir = (muzzle - pivot).normalized()
		s.live = true
		s.vel = dir * Tuning.SHOT_SPEED
		s.left = Tuning.SHOT_LIFE
		s.by = by
		s.node.visible = true
		s.node.material_override.albedo_color = by.colour
		s.node.material_override.emission = by.colour
		s.node.look_at_from_position(muzzle, muzzle + dir, Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT)
		return


func _physics_process(delta: float) -> void:
	for s in _shots:
		if not s.live:
			continue
		var from: Vector3 = s.node.position
		var to: Vector3 = from + s.vel * delta
		var hit := _ray(from, to, s.by)
		s.left -= delta
		if hit:
			_land(hit, s.by)
		if hit or s.left <= 0.0:
			s.live = false
			s.node.visible = false
		else:
			s.node.position = to
	for k in _sparks:
		if k.left > 0.0:
			k.left -= delta
			k.node.scale = Vector3.ONE * maxf(k.left / 0.12, 0.01)
			k.node.visible = k.left > 0.0


func _land(hit: Dictionary, by: Mech) -> void:
	if hit.collider is Mech and hit.collider.team != by.team:
		made_sound.emit("hit", hit.position, 1.0)
		hit.collider.take_hit(Tuning.SHOT_DAMAGE * by.power, by)
	else:
		made_sound.emit("hit_cover", hit.position, 1.0)
	for k in _sparks:
		if k.left <= 0.0:
			k.left = 0.12
			k.node.position = hit.position
			k.node.visible = true
			return


func _ray(from: Vector3, to: Vector3, by: Mech) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to, Arena.WORLD_LAYER | Arena.MECH_LAYER, [by.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(q)


func _glow(size: Vector3) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = BoxMesh.new()
	n.mesh.size = size
	var m := StandardMaterial3D.new()
	m.emission_enabled = true
	m.emission = Color("ffd9a0")
	m.emission_energy_multiplier = 3.0
	n.material_override = m
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.visible = false
	add_child(n)
	return n
