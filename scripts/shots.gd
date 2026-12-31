class_name Shots
extends Node3D
## All the bullets. Each flies one straight line from the gun barrel, in full 3D, and stops
## at the first thing in its way. Only a player on MAX aim assist has shots that curve a little (_curve). Bullets and sparks are reused, never made during a fight.
## Rockets fly a straight line too, but start slowly and speed up, and blow up where they land (_explode).
## This file decides who a blast hurts and shoves; blast.gd draws it.

signal made_sound(what: String, at: Vector3, strength: float)
signal exploded(at: Vector3, on_floor: bool)
signal thumped(at: Vector3, way: Vector3)   # a hammer landed on something
signal smoked(at: Vector3)                  # a rocket left a puff of smoke behind

const COUNT := 80
const ROCKETS := 12
const PUFF_GAP := 0.045                     # seconds between the puffs of a rocket's trail

var arena: Arena                            # for the crates a shot or a blast can break
var mechs: Array = []                       # every mech in the match: a blast shoves them all
var _rockets := []      # {node, live, dir, speed, left, by, puff}

var _shots := []        # {node, live, vel, left, by, catch}
var _sparks := []       # {node, left}


func _ready() -> void:
	for i in COUNT:
		var n := _glow(Vector3(0.22, 0.22, 1.6))
		_shots.append({"node": n, "live": false, "vel": Vector3.ZERO, "left": 0.0, "by": null, "catch": 0.0})
	for i in 32:
		_sparks.append({"node": _glow(Vector3.ONE * 0.7), "left": 0.0})
	for i in ROCKETS:
		_rockets.append({"node": _rocket(), "live": false, "dir": Vector3.FORWARD, "speed": 0.0, "left": 0.0, "by": null, "puff": 0.0})


func clear() -> void:
	for s in _shots + _rockets:
		s.live = false
		s.node.visible = false


## Every rocket there is, flying or not: {node, live, dir, ...} (blast_max.gd gives each a flame and a line of smoke).
func rockets() -> Array:
	return _rockets


func rockets_flying() -> int:
	return _rockets.filter(func(r): return r.live).size()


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
		s.catch = by.input.assist().catch
		s.node.visible = true
		s.node.material_override.albedo_color = by.colour
		s.node.material_override.emission = by.colour
		s.node.look_at_from_position(muzzle, muzzle + dir, Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT)
		return


func _physics_process(delta: float) -> void:
	for s in _shots:
		if not s.live:
			continue
		if s.catch > 0.0:
			_curve(s, delta)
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
	for r in _rockets:
		if r.live:
			_fly(r, delta)
	for k in _sparks:
		if k.left > 0.0:
			k.left -= delta
			k.node.scale = Vector3.ONE * maxf(k.left / 0.12, 0.01)
			k.node.visible = k.left > 0.0


## Forgiving shots: close to a mech it would only just miss, a shot curves towards it. It looks at where the mech
## is, not where it is going, and turns slowly, so a dodge still beats it. Never towards a mech behind cover.
func _curve(s: Dictionary, delta: float) -> void:
	var at: Vector3 = s.node.position
	var dir: Vector3 = s.vel.normalized()
	for f: Mech in s.by.foes:
		var ahead := (f.chest() - at).dot(dir)
		if not f.alive or ahead <= 0.0 or ahead > Tuning.CATCH_FROM:
			continue
		var pass_by := at + dir * ahead
		var body := f.global_position
		body.y = clampf(pass_by.y, body.y + 0.5, body.y + f._shape.height - 0.5)
		var miss: float = pass_by.distance_to(body) - Mech.KINDS[f.kind].radius
		if miss <= -0.2 or miss > s.catch:
			continue               # it hits anyway, or it is too far off
		var see := _ray(at, body, s.by)
		if not see or see.collider != f:
			continue
		var to := (body - at).normalized()
		dir = dir.slerp(to, minf(deg_to_rad(Tuning.CATCH_TURN) * delta / maxf(dir.angle_to(to), 0.0001), 1.0)).normalized()
		s.vel = dir * Tuning.SHOT_SPEED
		s.node.look_at_from_position(at, at + dir, Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT)
		return


func _land(hit: Dictionary, by: Mech) -> void:
	if hit.collider is Mech and hit.collider.team != by.team:
		made_sound.emit("hit", hit.position, 1.0)
		hit.collider.take_hit(Tuning.SHOT_DAMAGE * by.power, by)
	else:
		made_sound.emit("hit_cover", hit.position, 1.0)
		if arena and not hit.collider is Mech:
			arena.hurt(hit.collider, Tuning.SHOT_DAMAGE * by.power, (hit.position - by.global_position).normalized())
	for k in _sparks:
		if k.left <= 0.0:
			k.left = 0.12
			k.node.position = hit.position
			k.node.visible = true
			return


# ---------- rockets ----------

## A rocket leaves the pod. If the pod is poked into cover, or cover is between the mech and its pod, it blows up there.
func launch(by: Mech, pivot: Vector3, muzzle: Vector3, at: Vector3) -> void:
	var dir := (at - muzzle).normalized()
	if dir.dot(muzzle - pivot) <= 0.0:       # aiming closer than the front of the pod
		dir = (muzzle - pivot).normalized()
	var inside := Vector3(by.global_position.x, pivot.y, by.global_position.z)
	for leg in [[inside, pivot], [pivot, muzzle]]:
		var hit := _ray(leg[0], leg[1], by)
		if hit:
			_explode(hit.position, (leg[1] - leg[0]).normalized(), by, hit.collider)
			return
	for r in _rockets:
		if r.live:
			continue
		r.live = true
		r.dir = dir
		r.speed = Tuning.ROCKET_START
		r.left = Tuning.ROCKET_LIFE
		r.by = by
		r.puff = 0.0
		r.node.visible = true
		r.node.look_at_from_position(muzzle, muzzle + dir, Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT)
		return


func _fly(r: Dictionary, delta: float) -> void:
	r.speed = minf(r.speed + Tuning.ROCKET_PUSH * delta, Tuning.ROCKET_TOP)
	var from: Vector3 = r.node.position
	var to: Vector3 = from + r.dir * r.speed * delta
	var hit := _ray(from, to, r.by)
	r.left -= delta
	if hit or r.left <= 0.0:
		r.live = false
		r.node.visible = false
		_explode(hit.position if hit else to, r.dir, r.by, hit.collider if hit else null)
		return
	r.node.position = to
	r.puff -= delta
	if r.puff <= 0.0:
		r.puff = PUFF_GAP
		smoked.emit(from - r.dir * 0.8)


## A blast: it hurts the other side's mechs, less the further off they are, and shoves every mech near it, the one
## that fired it as well (which is not hurt by it: Claude's choice). Cover in between stops both. It breaks crates.
## `direct` is what the rocket landed on, or null.
func _explode(at: Vector3, dir: Vector3, by: Mech, direct: Object) -> void:
	var from := at - dir * 0.3               # just outside whatever it landed on
	var hurt := false
	for m: Mech in mechs:
		if not is_instance_valid(m):
			continue
		var feet := m.global_position
		var near := Vector3(feet.x, clampf(at.y, feet.y + 0.4, feet.y + m._shape.height - 0.4), feet.z)
		var gap := maxf(at.distance_to(near) - Mech.KINDS[m.kind].radius, 0.0)
		m.jolt(clampf(1.0 - at.distance_to(m.chest()) / Tuning.CAM_KICK_FAR, 0.0, 1.0))
		var part := clampf((Tuning.BLAST_REACH - gap) / (Tuning.BLAST_REACH - Tuning.BLAST_FULL), 0.0, 1.0)
		if part <= 0.0 or not (m == direct or _open(from, near) or _open(from, m.chest())):
			continue
		if m.team != by.team and m.alive and m.can_act:
			m.take_hit(Tuning.ROCKET_DAMAGE * part * by.power, by)
			hurt = true
		var away := m.chest() - from
		away.y = 0.0
		m.shove((away.normalized() * Tuning.BLAST_SHOVE + Vector3(0, Tuning.BLAST_LIFT, 0)) * part)
	if arena:
		for c in arena.crates():
			var half: Vector3 = c[2] / 2.0
			var near: Vector3 = at.clamp(c[1] - half, c[1] + half)
			var part := clampf((Tuning.BLAST_REACH - at.distance_to(near)) / (Tuning.BLAST_REACH - Tuning.BLAST_FULL), 0.0, 1.0)
			if part > 0.0:
				arena.hurt(c[0], Tuning.ROCKET_DAMAGE * Tuning.BLAST_CRATES * part * by.power, (c[1] - from).normalized())
	made_sound.emit("explosion", at, 1.0)
	if hurt:
		made_sound.emit("hit", at, 1.0)      # the ring that tells you that you hit
	exploded.emit(at, at.y < 2.5)


## A blow from `by` with a hammer or a fist (`m`: Tuning.melee), going `way`: it hurts and throws back the mechs in front of it, and smashes crates. Cover in
## between stops it. True if it landed on anything.
func hammer(by: Mech, way: Vector3, m: Dictionary = Tuning.melee(Mech.HAMMER)) -> bool:
	var side := way.cross(Vector3.UP)
	var at := Vector3.ZERO
	var landed := false
	var hurt := false
	for f: Mech in mechs:
		if not is_instance_valid(f) or f == by or not f.alive:
			continue
		var to := f.global_position - by.global_position
		var wide: float = Mech.KINDS[f.kind].radius
		if absf(to.y) > 4.0 or to.dot(way) < 0.0 or to.dot(way) > m.reach + wide or absf(to.dot(side)) > m.wide + wide or not _open(by.chest(), f.chest()):
			continue
		if f.team != by.team and f.can_act:
			f.take_hit(m.damage * by.power, by)
			hurt = true
		f.shove(way * m.shove + Vector3(0, m.lift, 0))
		f.jolt(m.loud)
		at = f.chest() - way * wide
		landed = true
	if arena:
		for c in arena.crates():
			var half: Vector3 = c[2] / 2.0
			var near: Vector3 = (by.global_position + way * m.reach * 0.5 + Vector3(0, 1.5, 0)).clamp(c[1] - half, c[1] + half)
			var to := near - by.global_position
			if to.dot(way) < 0.0 or to.dot(way) > m.reach or absf(to.dot(side)) > m.wide or absf(to.y) > 4.0:
				continue
			arena.hurt(c[0], m.damage * m.crates * by.power, way)
			if not landed:
				at = near
			landed = true
	if landed:
		by.jolt(0.45 * m.loud)
		made_sound.emit("hammer_hit", at, m.loud)
		if m.loud >= 1.0:
			thumped.emit(at, way)
	if hurt:
		made_sound.emit("hit", at, 1.0)      # the ring that tells you that you hit
	return landed


## A hammer rings off something that a blow can't hurt.
func clang(by: Mech, at: Vector3, way: Vector3, loud := 1.0) -> void:
	by.jolt(0.45 * loud)
	made_sound.emit("hammer_hit", at, 0.8 * loud)
	if loud >= 1.0:
		thumped.emit(at, way)


## Nothing solid between a blast and a spot.
func _open(from: Vector3, to: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, to, Arena.WORLD_LAYER)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _rocket() -> Node3D:
	var n := Node3D.new()
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color("3a3f47")
	dark.metallic = 0.4
	var red := StandardMaterial3D.new()
	red.albedo_color = Color("c8402a")
	# it looks along -Z; a tube stands up, so each is laid down
	for part in [[0.17, 0.17, 1.0, 0.0, dark], [0.02, 0.17, 0.4, -0.7, red]]:
		var body := MeshInstance3D.new()
		body.mesh = CylinderMesh.new()
		body.mesh.top_radius = part[0]
		body.mesh.bottom_radius = part[1]
		body.mesh.height = part[2]
		body.mesh.radial_segments = 10
		body.mesh.rings = 0
		body.rotation.x = -PI / 2.0
		body.position.z = part[3]
		body.material_override = part[4]
		body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(body)
	var flame := _glow(Vector3(0.24, 0.24, 1.1))
	remove_child(flame)
	flame.position.z = 1.05
	flame.visible = true
	n.add_child(flame)
	n.visible = false
	add_child(n)
	return n


func _ray(from: Vector3, to: Vector3, by: Mech) -> Dictionary:
	return by.ray(from, to)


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
