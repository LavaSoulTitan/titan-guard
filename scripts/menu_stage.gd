class_name MenuStage
extends SubViewportContainer
## The picture behind the menu: the players' mechs standing on the deck, wearing what they have picked.
## It has a world of its own, thrown away when a match starts. The tablet draws it only when something changes, so the
## menu costs it no speed.

const EYE := Vector3(0.5, 2.6, 19.0)
const LOOK := Vector3(1.0, 3.3, 7.5)
const WIDE := 76.7             # degrees from side to side, whatever the shape of the screen
## Where each mech stands and the way it faces (degrees): two players, or one alone.
const TWO := [[Vector3(2.4, 0, 7.5), 205.0], [Vector3(8.2, 0, 6.0), 160.0]]
const ONE := [[Vector3(4.6, 0, 8.5), 205.0]]
## A mech standing still; see MechModel.pose.
const STILL := {"speed": 0.0, "turning": 0.0, "on_floor": true, "up": 0.0, "fall": 0.0, "phase": 0.0, "run": 0.0, "duck": 0.0,
	"crouch": 0.12, "back": false, "legs": 0.0, "hull": 0.0, "above": 0.0, "glow": 0.0}
const DRAWS := 3               # pictures the tablet draws after a change

var models: Array = []         # what each one stands on, with its MechModel in it
var camera := Camera3D.new()
var _view := SubViewport.new()
var _worn: Array = []          # what each mech was made from
var _draws := DRAWS


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	stretch = true
	_view.own_world_3d = true
	_view.handle_input_locally = false
	_view.msaa_3d = Viewport.MSAA_DISABLED if Tablet.on else Viewport.MSAA_4X
	add_child(_view)
	_view.add_child(Arena.new())
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.fov = WIDE
	camera.far = 1500.0
	camera.cull_mask = Arena.camera_mask(0)
	_view.add_child(camera)
	camera.look_at_from_position(EYE, LOOK)
	camera.make_current()
	resized.connect(draw_again)
	resized.connect(_fit)
	_fit()


## On a big screen the 3D is drawn no taller than 1080 and stretched. Measured on the parent's PC (4K, 2026-12-31): at
## full size with 4x smoothing this picture takes 1.1 GB of graphics memory, as much as a match. Swapping one for the
## other with little memory free dropped the game from 600 frames a second to 17. At half size it is 0.4 GB and never did.
func _fit() -> void:
	if not Tablet.on:           # never a scale below 1 with MSAA on the tablet, and it has none here
		_view.scaling_3d_scale = clampf(1080.0 / maxf(size.y, 1.0), 0.5, 1.0)


## wear: [kind, [left side, right side], paint] for each player. Only a mech that changed is made again.
func show_mechs(wear: Array) -> void:
	if wear == _worn:
		return
	for i in maxi(wear.size(), models.size()):
		if wear.size() == _worn.size() and wear[i] == _worn[i]:
			continue
		if i < models.size() and models[i]:
			models[i].queue_free()
			models[i] = null
		if i >= wear.size():
			continue
		var m: MechModel = TankerModel.new() if wear[i][0] == Mech.TANKER else MechModel.new()
		m.sides = wear[i][1].duplicate()
		m.setup(wear[i][2])
		var stand := Node3D.new()      # a model expects to be on something that moves it about
		_view.add_child(stand)
		stand.add_child(m)
		var spot: Array = (ONE if wear.size() == 1 else TWO)[i]
		stand.position = spot[0]
		stand.rotation.y = deg_to_rad(spot[1])
		m.reset()
		m.pose(0.0, STILL)
		if i < models.size():
			models[i] = stand
		else:
			models.append(stand)
	models.resize(wear.size())
	_worn = wear.duplicate(true)
	draw_again()


## Where on the screen a mech's feet are.
func feet(i: int) -> Vector2:
	return camera.unproject_position(models[i].position)


func draw_again() -> void:
	_draws = DRAWS


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_APPLICATION_RESUMED:
		draw_again()             # Android may have thrown the picture away


func _process(_delta: float) -> void:
	_draws -= 1
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if _draws >= 0 or not Tablet.on else SubViewport.UPDATE_DISABLED
