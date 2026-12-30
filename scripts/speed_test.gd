class_name SpeedTest
extends Control
## Tablet only. Draws the same fight in different ways for a few seconds each and shows how many pictures a second
## each way gives, so we can tell what is slowing the tablet down. Settings go back to normal afterwards.

const EACH := 3.5          # seconds; the first one doesn't count
const WAYS := ["AS PLAYED", "HALF AS SHARP", "NO MECHS", "NO COVER OR WALL", "NO SHIPS OR CRANES", "NO SEA", "NO FLOOR", "NO SKY",
	"NO ARENA", "NO BARS OR BUTTONS", "AS PLAYED AGAIN"]

var main: Node
var results: Array = []    # [name, pictures a second, longest wait in ms, ms spent telling the graphics chip what to draw]
var _at := -1
var _t := 0.0
var _frames := 0
var _worst := 0.0
var _telling := 0.0


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	_measure(true)
	_next()


func _exit_tree() -> void:
	_measure(false)


func _measure(yes: bool) -> void:
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), yes)
	if not main.views.is_empty():
		RenderingServer.viewport_set_measure_render_time(main.views[0]._view.get_viewport_rid(), yes)


func _process(delta: float) -> void:
	if main.views.is_empty():
		queue_free()               # back to the menu
		return
	# a fight that never ends, seen while turning slowly on the spot
	main.time_left = Tuning.ROUND_TIME
	for m in main.mechs:
		m.health = m.max_health
	main.mechs[0].yaw += 45.0 * delta
	if _at >= WAYS.size():
		return
	_t += delta
	if _t < 1.0 or main.state != main.State.FIGHT:
		if main.state != main.State.FIGHT:
			_t = 0.0
		return
	_frames += 1
	_worst = maxf(_worst, delta)
	for v: Viewport in [get_viewport(), main.views[0]._view]:
		_telling += RenderingServer.viewport_get_measured_render_time_cpu(v.get_viewport_rid())
	_telling += RenderingServer.get_frame_setup_time_cpu()
	if _t >= EACH:
		results.append([WAYS[_at], _frames / (_t - 1.0), _worst * 1000.0, _telling / _frames])
		print("SPEED ", results[-1])
		_next()


func _next() -> void:
	_at += 1
	_t = 0.0
	_frames = 0
	_worst = 0.0
	_telling = 0.0
	var way: String = WAYS[_at] if _at < WAYS.size() else ""
	var v: PlayerView = main.views[0]
	v.set_picture()
	if way == "HALF AS SHARP":
		v._view.scaling_3d_scale *= 0.5
	for m in main.mechs:
		m.visible = way != "NO MECHS"
	main.arena.visible = way != "NO ARENA"
	for part in [["Cover0", "NO COVER OR WALL"], ["Far", "NO SHIPS OR CRANES"], ["Sea", "NO SEA"], ["Floor", "NO FLOOR"]]:
		main.arena.find_child(part[0], true, false).visible = way != part[1]
	main.arena.find_child("Sky", true, false).environment.background_mode = Environment.BG_COLOR if way == "NO SKY" else Environment.BG_SKY
	v._hud.visible = way != "NO BARS OR BUTTONS"
	if main._touch:
		main._touch.modulate.a = 1.0 if v._hud.visible else 0.0
	queue_redraw()


func _draw() -> void:
	var k := size.y / 1080.0
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(k, k))
	var font := ThemeDB.fallback_font
	if _at < WAYS.size():
		draw_string(font, Vector2(40, 260), "SPEED TEST %d OF %d: %s" % [_at + 1, WAYS.size(), WAYS[_at]], HORIZONTAL_ALIGNMENT_LEFT, -1, 30)
		return
	draw_rect(Rect2(40, 130, 1300, 90 + results.size() * 46), Color(0.05, 0.07, 0.12, 0.92))
	draw_string(font, Vector2(70, 185), "SPEED TEST DONE, PICTURE: " + Tablet.PICTURES[Settings.picture].name, HORIZONTAL_ALIGNMENT_LEFT, -1, 32)
	for i in results.size():
		var r: Array = results[i]
		draw_string(font, Vector2(70, 238 + i * 46), "%s:  %.0f FPS,  longest wait %.0f ms,  drawing orders %.1f ms" % r, HORIZONTAL_ALIGNMENT_LEFT, -1, 28)
