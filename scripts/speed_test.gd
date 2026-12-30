class_name SpeedTest
extends Control
## Tablet only. Draws the same fight in different ways for a few seconds each and shows how many pictures a second
## each way gives, so we can tell what is slowing the tablet down. Settings go back to normal afterwards.

const EACH := 4.0          # seconds; the first one doesn't count
const WAYS := ["AS PLAYED", "HALF AS SHARP", "NO MECHS", "NO ARENA", "NO BARS OR BUTTONS", "60 STEPS A SECOND", "AS PLAYED AGAIN"]

var main: Node
var results: Array = []    # [name, pictures a second, longest wait in ms, ms of game rules]
var _at := -1
var _t := 0.0
var _frames := 0
var _worst := 0.0
var _rules := 0.0


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	_next()


func _exit_tree() -> void:
	Engine.physics_ticks_per_second = 120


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
	_rules += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
	if _t >= EACH:
		results.append([WAYS[_at], _frames / (_t - 1.0), _worst * 1000.0, _rules / _frames * 1000.0])
		print("SPEED ", results[-1])
		_next()


func _next() -> void:
	_at += 1
	_t = 0.0
	_frames = 0
	_worst = 0.0
	_rules = 0.0
	var way: String = WAYS[_at] if _at < WAYS.size() else ""
	var v: PlayerView = main.views[0]
	v.set_picture()
	if way == "HALF AS SHARP":
		v._view.scaling_3d_scale *= 0.5
	for m in main.mechs:
		m.visible = way != "NO MECHS"
	main.arena.visible = way != "NO ARENA"
	v._hud.visible = way != "NO BARS OR BUTTONS"
	if main._touch:
		main._touch.modulate.a = 1.0 if v._hud.visible else 0.0
	Engine.physics_ticks_per_second = 60 if way == "60 STEPS A SECOND" else 120
	queue_redraw()


func _draw() -> void:
	var k := size.y / 1080.0
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(k, k))
	var font := ThemeDB.fallback_font
	if _at < WAYS.size():
		draw_string(font, Vector2(40, 260), "SPEED TEST %d OF %d: %s" % [_at + 1, WAYS.size(), WAYS[_at]], HORIZONTAL_ALIGNMENT_LEFT, -1, 30)
		return
	draw_rect(Rect2(40, 230, 1130, 90 + results.size() * 48), Color(0.05, 0.07, 0.12, 0.92))
	draw_string(font, Vector2(70, 285), "SPEED TEST DONE, PICTURE: " + Tablet.PICTURES[Settings.picture].name, HORIZONTAL_ALIGNMENT_LEFT, -1, 32)
	for i in results.size():
		var r: Array = results[i]
		draw_string(font, Vector2(70, 340 + i * 48), "%s:  %.0f FPS,  longest wait %.0f ms,  rules %.1f ms" % r, HORIZONTAL_ALIGNMENT_LEFT, -1, 28)
