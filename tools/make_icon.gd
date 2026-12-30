extends SceneTree
## Makes the app's icons in art/ from the Rustback model. Needs a screen:
##   godot --path . --rendering-method gl_compatibility -s tools/make_icon.gd
## Then run it with --import. The tablet cuts the edges off, so the mech stays in the middle.

func _initialize() -> void:
	_make.call_deferred()


func _make() -> void:
	DirAccess.make_dir_absolute("res://art")
	var v := SubViewport.new()
	v.size = Vector2i(432, 432)
	v.own_world_3d = true
	v.transparent_bg = true
	v.msaa_3d = Viewport.MSAA_4X
	v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(v)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("b8cbe0")
	env.environment.ambient_light_energy = 0.55
	v.add_child(env)
	var model := MechModel.new()
	v.add_child(model)
	model.setup(Color("66753a"))
	var sun := DirectionalLight3D.new()
	sun.light_energy = 1.3
	v.add_child(sun)
	sun.look_at_from_position(Vector3(-4, 7, -6), Vector3.ZERO)
	var cam := Camera3D.new()
	cam.fov = 26.0
	v.add_child(cam)
	cam.look_at_from_position(Vector3(-7.5, 5.2, -13.0), Vector3(0.1, 3.3, 0))
	for i in 5:
		await process_frame
	await RenderingServer.frame_post_draw
	var front := v.get_texture().get_image()
	front.convert(Image.FORMAT_RGBA8)
	front.save_png("res://art/icon_fg_432.png")
	var back := Image.create(432, 432, false, Image.FORMAT_RGBA8)
	for y in 432:
		for x in 432:
			var c := Color("d99a1e").lerp(Color("8f3d1c"), y / 431.0)
			back.set_pixel(x, y, c)
	back.save_png("res://art/icon_bg_432.png")
	back.blend_rect(front, Rect2i(0, 0, 432, 432), Vector2i.ZERO)
	var whole := back.get_region(Rect2i(66, 66, 300, 300))
	whole.resize(192, 192, Image.INTERPOLATE_LANCZOS)
	whole.save_png("res://art/icon_192.png")
	whole.resize(128, 128, Image.INTERPOLATE_LANCZOS)
	whole.save_png("res://art/icon.png")
	quit()
