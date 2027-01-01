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
## The garage looks straight at them, one in the middle of each half of the screen and in its upper part.
const GARAGE_EYE := Vector3(26.5, 5.0, 25.2)
const GARAGE_LOOK := Vector3(26.5, 2.1, 12.0)
const GARAGE_TURN := 22.0      # how far each mech is turned away from facing the camera, degrees
const GARAGE_BACK := 150.0     # and how much further while its back is being chosen
## A mech standing still; see MechModel.pose.
const STILL := {"speed": 0.0, "turning": 0.0, "on_floor": true, "up": 0.0, "fall": 0.0, "phase": 0.0, "run": 0.0, "duck": 0.0,
	"crouch": 0.12, "back": false, "legs": 0.0, "hull": 0.0, "above": 0.0, "glow": 0.0}
const DRAWS := 3               # pictures the tablet draws after a change

var models: Array = []         # what each one stands on, with its MechModel in it
var camera := Camera3D.new()
var _view := SubViewport.new()
var _worn: Array = []          # what each mech was made from
var _draws := DRAWS
var _garage := false
var _backs := [false, false]   # which mechs are showing their backs
var _arena := Arena.new()
var _bay: GarageBay


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	stretch = true
	_view.own_world_3d = true
	_view.handle_input_locally = false
	_view.msaa_3d = Viewport.MSAA_DISABLED if Tablet.on else Viewport.MSAA_4X
	add_child(_view)
	_view.add_child(_arena)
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
		_stand(stand, i, wear.size())
		m.reset()
		m.pose(0.0, STILL)
		if i < models.size():
			models[i] = stand
		else:
			models.append(stand)
	models.resize(wear.size())
	_worn = wear.duplicate(true)
	draw_again()


func _stand(stand: Node3D, i: int, of: int) -> void:
	if _garage:                # in the middle of its half of the screen, and turned the same way as seen from the camera
		stand.position = Vector3(GARAGE_EYE.x + ((i * 2.0 - 1.0) * _across() if of == 2 else 0.0), 0, GARAGE_LOOK.z)
		stand.rotation.y = _facing(stand, i)
		return
	var spot: Array = (ONE if of == 1 else TWO)[i]
	stand.position = spot[0]
	stand.rotation.y = deg_to_rad(spot[1])


## The way a mech in the garage faces: turned the same for each as the camera sees it, or showing its back.
func _facing(stand: Node3D, i: int) -> float:
	var to_eye := GARAGE_EYE - stand.position
	return PI + atan2(to_eye.x, to_eye.z) + deg_to_rad(GARAGE_TURN + (GARAGE_BACK if _backs[i] else 0.0))


func show_back(i: int, on: bool) -> void:
	_backs[i] = on


## Where on the screen a point this high above a mech's feet is.
func on_screen(i: int, high: float) -> Vector2:
	return camera.unproject_position(models[i].position + Vector3(0, high, 0))


## How far to the side of the garage's camera the middle of a half of the screen is, where the mechs stand.
func _across() -> float:
	var ahead := (GARAGE_LOOK - GARAGE_EYE).normalized()
	var deep := (Vector3(GARAGE_EYE.x, 2.5, GARAGE_LOOK.z) - GARAGE_EYE).dot(ahead)
	return 0.5 * tan(deg_to_rad(WIDE / 2.0)) * deep


## The garage's view of the mechs, or the home screen's.
func set_garage(on: bool) -> void:
	if on == _garage:
		return
	_garage = on
	_backs = [false, false]
	camera.look_at_from_position(GARAGE_EYE if on else EYE, GARAGE_LOOK if on else LOOK)
	if on and not _bay:
		_bay = GarageBay.new(GarageBay.STUDIO if Tablet.on else GarageBay.HANGAR, _across())
		_bay.position = Vector3(GARAGE_EYE.x, 0, GARAGE_LOOK.z)
		_view.add_child(_bay)
	_arena.visible = not on
	if _bay:
		_bay.visible = on
		camera.environment = _bay.env if on else null
	for i in models.size():
		_stand(models[i], i, models.size())
	draw_again()


## Where on the screen a mech's feet are.
func feet(i: int) -> Vector2:
	return camera.unproject_position(models[i].position)


func draw_again() -> void:
	_draws = DRAWS


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_APPLICATION_RESUMED:
		draw_again()             # Android may have thrown the picture away


func _process(delta: float) -> void:
	if _garage:                    # a mech turns round smoothly to show its back, and back again
		for i in models.size():
			var to := _facing(models[i], i)
			if absf(angle_difference(models[i].rotation.y, to)) > 0.002:
				models[i].rotation.y = lerp_angle(models[i].rotation.y, to, 1.0 - exp(-7.0 * delta))
				draw_again()
	_draws -= 1
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if _draws >= 0 or not Tablet.on else SubViewport.UPDATE_DISABLED
