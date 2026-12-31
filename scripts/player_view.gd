class_name PlayerView
extends SubViewportContainer
## One player's picture: a camera behind their mech, with their own crosshair, health and ammo.

var mech: Mech
var arena: Arena
var camera := Camera3D.new()
var whole := false             # draw straight to the screen; only for one player on the tablet
var _own := SubViewport.new()
var _view: Viewport = _own     # what this player's picture is drawn in now
var _hud := Control.new()


func _ready() -> void:
	stretch = true
	clip_contents = true
	_own.msaa_3d = Viewport.MSAA_4X
	_own.world_3d = get_tree().root.find_world_3d()
	camera.fov = mech.cam.fov
	camera.far = 1500.0
	camera.cull_mask = Arena.camera_mask(mech.pid)
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud.draw.connect(_draw_hud)
	set_whole(whole)


## Two players each need a picture of their own, which is then copied to the screen. One player on the tablet doesn't, and
## leaving it out saves the graphics chip going over every dot of the screen a few more times.
func set_whole(yes: bool) -> void:
	whole = yes
	for n in [camera, _hud]:
		if n.get_parent():
			n.get_parent().remove_child(n)
	if _own.get_parent():
		remove_child(_own)
	get_viewport().scaling_3d_scale = 1.0
	_view = get_viewport() if whole else _own
	if not whole:
		add_child(_own)
	var to: Node = self if whole else _own
	to.add_child(camera)
	to.add_child(_hud)
	camera.make_current()
	set_picture()


func _exit_tree() -> void:
	if whole:
		get_viewport().scaling_3d_scale = 1.0


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and not _own.is_inside_tree():
		_own.free()


## The tablet's PICTURE choice; does nothing on the PC.
func set_picture() -> void:
	Tablet.set_view(_view)


func _process(_delta: float) -> void:
	camera.global_transform = mech.camera_transform()
	# a blast nearby thumps the picture: one dip that eases back, never a shake. The aim doesn't move.
	camera.global_position.y -= Tuning.CAM_KICK * mech.kick * mech.kick
	camera.fov = mech.cam.fov + Tuning.SPRINT_FOV * smoothstep(0.0, 1.0, mech._run) + Tuning.CAM_KICK_FOV * mech.kick
	_hud.queue_redraw()


func _physics_process(_delta: float) -> void:
	# the tablet looks 30 times a second, the PC 120
	if not Tablet.on or Engine.get_physics_frames() % 4 == 0:
		arena.set_ghosts(mech.pid, _in_the_way())


## Cover between the camera and the mech's legs, chest or head.
func _in_the_way() -> Array:
	var out := []
	var eye := mech.camera_transform().origin
	var space := mech.get_world_3d().direct_space_state
	for h in [0.8, 3.0, 4.8]:
		var skip: Array[RID] = []
		for i in 4:
			var q := PhysicsRayQueryParameters3D.create(eye, mech.global_position + Vector3(0, h, 0), Arena.WORLD_LAYER, skip)
			q.hit_from_inside = true
			var hit := space.intersect_ray(q)
			if not hit:
				break
			skip.append(hit.rid)
			if not hit.collider in out:
				out.append(hit.collider)
	return out


# ---------- heads-up display ----------

func _draw_hud() -> void:
	var k := size.y / 1080.0        # drawn for a 1080 high screen, sharp at any size
	var w := size.x / k
	_hud.draw_set_transform(Vector2.ZERO, 0.0, Vector2(k, k))
	var font := ThemeDB.fallback_font
	var mid := Vector2(w / 2.0, 540.0)

	# the other mech's name and health, only while it can be seen
	for f: Mech in mech.foes:
		var top := f.global_position + Vector3(0, 6.0, 0)
		if not f.alive or camera.is_position_behind(top) or not _sees(f):
			continue
		var p := camera.unproject_position(top) / k
		_hud.draw_rect(Rect2(p.x - 80, p.y - 32, 160, 32), Color(0.05, 0.07, 0.12, 0.7))
		_hud.draw_string(font, p + Vector2(-74, -13), f.name, HORIZONTAL_ALIGNMENT_CENTER, 148, 16)
		_bar(Rect2(p.x - 74, p.y - 9, 148, 5), f.health / f.max_health, f.colour)

	for f: Mech in mech.mates:
		_draw_mate(f, k, w, font)

	# crosshair: red on a mech; the hit mark shows a shot landed
	var c := Color("ff5a4a") if mech.on_target else Color.WHITE
	for pass_ in 2:
		var col := Color(0, 0, 0, 0.6) if pass_ == 0 else c
		var t := 6.0 if pass_ == 0 else 2.5
		_hud.draw_arc(mid, 20.0, 0, TAU, 40, col, t, true)
		for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			_hud.draw_line(mid + d * 14.0, mid + d * 30.0, col, t, true)
		if mech.hit_mark > 0.0:
			for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
				_hud.draw_line(mid + d * 24.0, mid + d * 38.0, col, t + 1.5, true)
	# round the crosshair, where the player is looking: a ring that fills while it reloads, or what to press when it is empty
	if mech.reload_left > 0.0:
		_hud.draw_arc(mid, 46.0, 0, TAU, 48, Color(0, 0, 0, 0.45), 9.0, true)
		_hud.draw_arc(mid, 46.0, -PI / 2.0, -PI / 2.0 + TAU * _loaded(), 48, Color("ff9a3d"), 5.0, true)
	elif mech.ammo <= 0 and mech.alive:
		var press := mech.input.reload_button()
		var words := "EMPTY: PRESS RELOAD" if press == "RELOAD" else "EMPTY: PRESS %s TO RELOAD" % press
		_hud.draw_string_outline(font, mid + Vector2(-250, 84), words, HORIZONTAL_ALIGNMENT_CENTER, 500, 28, 8, Color(0, 0, 0, 0.7))
		_hud.draw_string(font, mid + Vector2(-250, 84), words, HORIZONTAL_ALIGNMENT_CENTER, 500, 28, Color("ff9a3d"))
	# an X where cover will stop the shot before it gets to the crosshair
	if mech.blocked != null and not camera.is_position_behind(mech.blocked):
		var b := camera.unproject_position(mech.blocked) / k
		for d in [Vector2(1, 1), Vector2(-1, 1)]:
			_hud.draw_line(b - d * 10.0, b + d * 10.0, Color(0, 0, 0, 0.6), 7.0, true)
			_hud.draw_line(b - d * 10.0, b + d * 10.0, Color("ff9a3d"), 3.0, true)

	# health, bottom left (with touch controls these three go to the top, out from under the thumbs)
	var up := Transform2D(0.0, Vector2(k, k), 0.0, Vector2(0, -952 * k))
	if mech.input.touch:
		_hud.draw_set_transform_matrix(up)
	_hud.draw_rect(Rect2(24, 972, 380, 84), Color(0.05, 0.07, 0.12, 0.75))
	_hud.draw_string(font, Vector2(40, 1008), mech.name, HORIZONTAL_ALIGNMENT_LEFT, 250, 26, mech.colour)
	_hud.draw_string(font, Vector2(288, 1008), str(int(ceilf(mech.health))), HORIZONTAL_ALIGNMENT_RIGHT, 100, 26)
	_bar(Rect2(40, 1022, 348, 20), mech.health / mech.max_health, mech.colour)
	if mech.input.touch:
		_hud.draw_set_transform_matrix(up.translated(Vector2(0, 68 * k)))
	# energy for sprinting and dodging, above the ammo
	_hud.draw_rect(Rect2(w - 264, 904, 240, 72), Color(0.05, 0.07, 0.12, 0.75))
	_hud.draw_string(font, Vector2(w - 248, 934), "BOOST", HORIZONTAL_ALIGNMENT_LEFT, 208, 22, Color(1, 1, 1, 0.5) if mech.tired else Color.WHITE)
	_bar(Rect2(w - 248, 946, 208, 14), mech.boost / 100.0, Color("7f8b99") if mech.tired or mech.boost < Tuning.DODGE_COST else Color("6fe0c8"))
	# ammo, bottom right
	var loading := mech.reload_left > 0.0
	var part := float(mech.ammo) / Tuning.MAGAZINE
	var low := part < Tuning.AMMO_LOW
	_hud.draw_rect(Rect2(w - 264, 984, 240, 72), Color(0.05, 0.07, 0.12, 0.75))
	_hud.draw_string(font, Vector2(w - 248, 1014), "RELOADING" if loading else "AMMO", HORIZONTAL_ALIGNMENT_LEFT, 208, 22)
	if not loading:
		_hud.draw_string(font, Vector2(w - 148, 1014), "%d / %d" % [mech.ammo, Tuning.MAGAZINE], HORIZONTAL_ALIGNMENT_RIGHT, 108, 22, Color("ff5a4a") if low else Color.WHITE)
	_bar(Rect2(w - 248, 1026, 208, 14), _loaded() if loading else part, Color("7f8b99") if loading else Color("ff5a4a") if low else Color("ff9a3d"))
	# rockets, to the left of the ammo: the left trigger's side on the left
	var filling := mech.rocket_reload > 0.0
	_hud.draw_rect(Rect2(w - 516, 984, 240, 72), Color(0.05, 0.07, 0.12, 0.75))
	if mech.left == Mech.HAMMER:
		# the bar empties as it swings and is full when it can swing again
		var whole := Tuning.HAMMER_WINDUP + Tuning.HAMMER_STRIKE + Tuning.HAMMER_REST
		_hud.draw_string(font, Vector2(w - 500, 1014), "HAMMER", HORIZONTAL_ALIGNMENT_LEFT, 208, 22)
		_bar(Rect2(w - 500, 1026, 208, 14), 1.0 if mech.swing < 0.0 else mech.swing / whole, Color("e0603a") if mech.swing < 0.0 else Color("7f8b99"))
	else:
		_hud.draw_string(font, Vector2(w - 500, 1014), "RELOADING" if filling else "ROCKETS", HORIZONTAL_ALIGNMENT_LEFT, 208, 22)
		if not filling:
			_hud.draw_string(font, Vector2(w - 400, 1014), "%d / %d" % [mech.rockets, Tuning.ROCKET_PACK], HORIZONTAL_ALIGNMENT_RIGHT, 108, 22, Color.WHITE if mech.rockets > 0 else Color("ff5a4a"))
		_bar(Rect2(w - 500, 1026, 208, 14), 1.0 - mech.rocket_reload / Tuning.ROCKET_RELOAD if filling else float(mech.rockets) / Tuning.ROCKET_PACK, Color("7f8b99") if filling else Color("e0603a"))
	_hud.draw_set_transform(Vector2.ZERO, 0.0, Vector2(k, k))
	# a soft edge when hit; it fades slowly, so a burst of hits glows instead of flashing
	if mech.hit_flash > 0.0:
		# and a curve round the crosshair on the side the shot came from (top = from in front)
		var from := camera.global_transform.basis.inverse() * (mech.hit_from - mech.global_position)
		var a := atan2(from.x, -from.z) - PI / 2.0
		_hud.draw_arc(mid, 150.0, a - 0.4, a + 0.4, 24, Color(1, 0.5, 0.35, 0.8 * mech.hit_flash / Tuning.HIT_GLOW), 12.0, true)
		_hud.draw_rect(Rect2(7, 7, w - 14, 1066), Color(1, 0.5, 0.35, 0.45 * mech.hit_flash / Tuning.HIT_GLOW), false, 14.0)


## The teammate: their name and health, through cover too. Shut down, a ring at the edge of the picture shows the way
## to them; it fills while they are being restarted. A player who is down sees their own ring in the middle.
func _draw_mate(f: Mech, k: float, w: float, font: Font) -> void:
	var orange := Color("ff9a3d")
	if not mech.alive:
		var c := Vector2(w / 2.0, 170.0)
		_ring(c, 44.0, mech.reboot, orange)
		_words(font, c + Vector2(0, 86), "SHUT DOWN", 34, orange)
		_words(font, c + Vector2(0, 122), "RESTARTING" if mech.reboot > 0.0 and f.alive else "YOUR TEAMMATE CAN RESTART YOU", 24, Color.WHITE)
		return
	var top := f.global_position + Vector3(0, 6.0 if f.alive else 4.5, 0)
	var behind := camera.is_position_behind(top)
	var p := camera.unproject_position(top) / k
	if f.alive:
		if not behind:
			_hud.draw_rect(Rect2(p.x - 80, p.y - 32, 160, 32), Color(0.05, 0.07, 0.12, 0.5))
			_hud.draw_string(font, p + Vector2(-74, -13), f.name, HORIZONTAL_ALIGNMENT_CENTER, 148, 16, f.colour)
			_bar(Rect2(p.x - 74, p.y - 9, 148, 5), f.health / f.max_health, f.colour)
		return
	if behind:      # to the side it is nearer to, low down
		var side := camera.global_transform.basis.inverse() * (top - camera.global_position)
		p = Vector2(0.0 if side.x < 0.0 else w, 700.0)
	p = p.clamp(Vector2(130, 180), Vector2(w - 130, 800))
	_ring(p, 34.0, f.reboot, orange)
	var far := mech.global_position.distance_to(f.global_position)
	_words(font, p + Vector2(0, 8), "%d m" % roundi(far), 20, Color.WHITE)
	_words(font, p + Vector2(0, 68), "RESTARTING" if far < Tuning.REBOOT_REACH else "GO TO %s" % f.name, 22, orange)


func _ring(at: Vector2, r: float, part: float, c: Color) -> void:
	_hud.draw_circle(at, r + 5.0, Color(0.05, 0.07, 0.12, 0.6))
	_hud.draw_arc(at, r, 0, TAU, 48, Color(1, 1, 1, 0.25), 7.0, true)
	if part > 0.0:
		_hud.draw_arc(at, r, -PI / 2.0, -PI / 2.0 + TAU * part, 48, c, 7.0, true)


## Words with a dark edge, `at` the middle of the line.
func _words(font: Font, at: Vector2, what: String, big: int, c: Color) -> void:
	_hud.draw_string_outline(font, at - Vector2(300, 0), what, HORIZONTAL_ALIGNMENT_CENTER, 600, big, 8, Color(0, 0, 0, 0.7))
	_hud.draw_string(font, at - Vector2(300, 0), what, HORIZONTAL_ALIGNMENT_CENTER, 600, big, c)


## How much of the reload is done, 0 to 1.
func _loaded() -> float:
	return 1.0 - mech.reload_left / Tuning.RELOAD_TIME


func _bar(r: Rect2, part: float, c: Color) -> void:
	_hud.draw_rect(r, Color(1, 1, 1, 0.18))
	_hud.draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(part, 0.0, 1.0), r.size.y)), c)


func _sees(f: Mech) -> bool:
	var q := PhysicsRayQueryParameters3D.create(camera.global_position, f.chest() + Vector3(0, 1.3, 0), Arena.WORLD_LAYER)
	var hit := mech.get_world_3d().direct_space_state.intersect_ray(q)
	return not hit or hit.collider in _in_the_way()
