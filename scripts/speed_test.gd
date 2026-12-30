class_name SpeedTest
extends Control
## Tablet only. Draws the same fight in different ways for a few seconds each and shows how many pictures a second
## each way gives, so we can tell what is slowing the tablet down. Settings go back to normal afterwards.
## Every way is tried twice, the second time in the opposite order: left alone, the tablet itself gets slower and slower
## (0.4 went from 41 to 11 FPS in two minutes with nobody touching it), which must not look like something a way did.
## Each picture's time is split in three: the game's rules, handing the picture to the graphics chip, and the wait after that.

const EACH := 3.0          # seconds; the first one doesn't count
const WAYS := ["AS PLAYED", "THE 0.4 WAY", "HALF AS SHARP", "NO ARENA", "NO 3D", "NO 3D, BARS OR BUTTONS", "NO RULES"]

var main: Node
var results: Array = []    # [name, pictures a second, the same the second time, longest wait in ms, then ms on rules, on drawing and waiting]
var _at := -1
var _t := 0.0
var _frames := 0
var _worst := 0.0
var _start := 0            # when this picture's work began, then when its drawing began (microseconds)
var _draw_from := 0
var _rules := 0
var _drawing := 0
var _touched := 0         # when the screen was last touched (ms), for the log
var _log_in := 0.0


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	get_tree().physics_frame.connect(_begin)
	get_tree().process_frame.connect(_begin)
	RenderingServer.frame_pre_draw.connect(_before_drawing)
	RenderingServer.frame_post_draw.connect(_after_drawing)
	_next()


func _begin() -> void:
	if _start == 0:
		_start = Time.get_ticks_usec()


func _before_drawing() -> void:
	_draw_from = Time.get_ticks_usec()
	if _start > 0 and _t >= 1.0:
		_rules += _draw_from - _start


func _after_drawing() -> void:
	if _t >= 1.0:
		_drawing += Time.get_ticks_usec() - _draw_from
	_start = 0


func _process(delta: float) -> void:
	if main.views.is_empty():
		queue_free()               # back to the menu
		return
	# a fight that never ends, seen while turning slowly on the spot
	main.time_left = Tuning.ROUND_TIME
	for m in main.mechs:
		m.health = m.max_health
	main.mechs[0].yaw += 45.0 * delta
	_log_in -= delta
	if _log_in <= 0.0:
		_log_in = 5.0
		print("SPEED now %d FPS, touched %d s ago" % [Engine.get_frames_per_second(), (Time.get_ticks_msec() - _touched) / 1000])
	if _at >= WAYS.size() * 2:
		return
	_t += delta
	if _t < 1.0 or main.state != main.State.FIGHT:
		if main.state != main.State.FIGHT:
			_t = 0.0
		return
	_frames += 1
	_worst = maxf(_worst, delta)
	if _t >= EACH:
		var each := (_t - 1.0) * 1000.0 / _frames
		var rules := _rules / 1000.0 / _frames
		var drawing := _drawing / 1000.0 / _frames
		if _at < WAYS.size():
			results.append([_way(), 1000.0 / each, 0.0, _worst * 1000.0, rules, drawing, maxf(each - rules - drawing, 0.0)])
		else:
			results[WAYS.size() * 2 - 1 - _at][2] = 1000.0 / each
		print("SPEED ", Tablet.PICTURES[Settings.picture].name, " ", _way(), " %.1f FPS, longest %.1f, rules %.1f, drawing %.1f, waiting %.1f" \
			% [1000.0 / each, _worst * 1000.0, rules, drawing, maxf(each - rules - drawing, 0.0)])
		_next()


func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch or e is InputEventScreenDrag:
		_touched = Time.get_ticks_msec()


func _way() -> String:
	var i := _at if _at < WAYS.size() else WAYS.size() * 2 - 1 - _at
	return WAYS[i] if i >= 0 else ""


func _next() -> void:
	_at += 1
	_t = 0.0
	_frames = 0
	_worst = 0.0
	_rules = 0
	_drawing = 0
	var way := _way()
	var v: PlayerView = main.views[0]
	var whole := way != "THE 0.4 WAY"
	if v.whole != whole:
		v.set_whole(whole)
		main._back.visible = not whole
	v.set_picture()
	if way == "HALF AS SHARP":
		v._view.scaling_3d_scale *= 0.5
	get_viewport().disable_3d = way.begins_with("NO 3D")
	main.arena.visible = way != "NO ARENA"
	v._hud.visible = not way.ends_with("BUTTONS")
	if main._touch:
		main._touch.modulate.a = 1.0 if v._hud.visible and way != "" else 0.0      # not on top of the results
	main._world.process_mode = PROCESS_MODE_DISABLED if way == "NO RULES" else PROCESS_MODE_PAUSABLE
	queue_redraw()


func _exit_tree() -> void:
	get_viewport().disable_3d = false
	if main._touch:
		main._touch.modulate.a = 1.0


func _draw() -> void:
	var k := size.y / 1080.0
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(k, k))
	var font := ThemeDB.fallback_font
	if _at < WAYS.size() * 2:
		draw_string(font, Vector2(40, 260), "SPEED TEST %d OF %d: %s" % [_at + 1, WAYS.size() * 2, _way()], HORIZONTAL_ALIGNMENT_LEFT, -1, 30)
		return
	draw_rect(Rect2(40, 130, 1600, 90 + results.size() * 46), Color(0.05, 0.07, 0.12, 0.92))
	draw_string(font, Vector2(70, 185), "SPEED TEST DONE, PICTURE: " + Tablet.PICTURES[Settings.picture].name, HORIZONTAL_ALIGNMENT_LEFT, -1, 32)
	for i in results.size():
		var r: Array = results[i]
		draw_string(font, Vector2(70, 238 + i * 46), "%s:  %.0f FPS, then %.0f,  longest %.0f ms,  rules %.1f,  drawing %.1f,  waiting %.1f" % r, HORIZONTAL_ALIGNMENT_LEFT, -1, 28)
