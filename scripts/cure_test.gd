class_name CureTest
extends Control
## Tablet only. Some way into any game the tablet draws fewer and fewer pictures a second, whatever is drawn. The speeds are
## 120 / 3, 120 / 4, 120 / 5 and so on: as if finished pictures wait in an ever longer queue for the screen. This plays a fight
## by itself until that has happened, then tries one possible cure after another, and last a limit from the first second.
## Nothing here changes how the game is normally played, and all of it is undone afterwards.
##
## Tried in version 0.6, no help: asking the screen for 60, a busy processor, rules 60 times a second, no 3D, a limit of 30 once it
## had already slowed down, and five seconds without drawing (but the game kept handing over pictures then).

const SINK_MIN := 30.0     # seconds
const SINK_MAX := 150.0
const SUNK := 26.0         # pictures a second that count as slowed down
const AFTER := 25.0        # how long to watch after a cure
const CURES := ["STOP FOR 0.1 SECONDS", "STOP FOR 0.5 SECONDS", "STOP FOR 3 SECONDS", "NEW SCREEN BUFFERS", "NEW MATCH"]
const LIMITS := [30, 40]   # each from the start of a new match
const LIMIT_TIME := 120.0

var main: Node
var results: Array = []    # [name, pictures a second before, the best after it, at the end]
var hurry := 1.0           # tests go through it faster
var _step := "sink"        # sink, after, limit, done
var _cure := 0             # goes on into LIMITS
var _t := 0.0
var _log_in := 0.0
var _gaps: Array = []      # when each picture of the last five seconds came
var _now := 0.0


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	if main.views.is_empty():
		queue_free()               # back to the menu
		return
	main.time_left = Tuning.ROUND_TIME
	for m in main.mechs:
		m.health = m.max_health
	main.mechs[0].yaw += 45.0 * delta
	# the real clock: `delta` never says more than 1/15 of a second
	var was := _now
	_now = Time.get_ticks_usec() / 1000000.0 if hurry == 1.0 else _now + delta
	_t += (_now - was) * hurry if was > 0.0 else 0.0
	_gaps.append(_now)
	while _now - _gaps[0] > 5.0 / hurry:
		_gaps.remove_at(0)
	_log_in -= delta
	if _log_in <= 0.0:
		_log_in = 5.0
		print("CURE now %.1f FPS, %s %s" % [speed(), _step, _name() if _step != "done" else ""])
		queue_redraw()
	if _step in ["after", "limit"] and _t > 6.0:
		results[-1][2] = maxf(results[-1][2], speed())
	match _step:
		"sink":
			if (_t > SINK_MIN and speed() < SUNK) or _t > SINK_MAX:
				_try()
		"after", "limit":
			if _t > (AFTER if _step == "after" else LIMIT_TIME):
				results[-1][3] = speed()
				print("CURE %s: %.1f before, %.1f at best, %.1f at the end" % results[-1])
				_cure += 1
				if _cure < CURES.size():
					_go("sink")
				elif _cure < CURES.size() + LIMITS.size():
					_try()
				else:
					Engine.max_fps = 0
					_go("done")


## Pictures a second over the last five seconds.
func speed() -> float:
	return (_gaps.size() - 1) / maxf(_gaps[-1] - _gaps[0], 0.001) if _gaps.size() > 1 else 0.0


func _name() -> String:
	return CURES[_cure] if _cure < CURES.size() else "NEVER MORE THAN %d" % LIMITS[_cure - CURES.size()]


func _go(step: String) -> void:
	_step = step
	_t = 0.0
	queue_redraw()


func _try() -> void:
	results.append([_name(), speed(), 0.0, 0.0])
	print("CURE trying ", _name())
	if _cure >= CURES.size():
		main.start(main.Mode.COMPUTER)
		Engine.max_fps = LIMITS[_cure - CURES.size()]
		_go("limit")
		return
	match CURES[_cure]:
		"STOP FOR 0.1 SECONDS":
			OS.delay_msec(100)
		"STOP FOR 0.5 SECONDS":
			OS.delay_msec(500)
		"STOP FOR 3 SECONDS":
			OS.delay_msec(int(3000 / hurry))
		"NEW SCREEN BUFFERS":
			_new_buffers()
		"NEW MATCH":
			main.start(main.Mode.COMPUTER)
	_go("after")


func _exit_tree() -> void:
	Engine.max_fps = 0


## Android's own switch, reached through its Java side: a slightly smaller picture for a moment, then the full one again.
func _new_buffers() -> void:
	if not Engine.has_singleton("AndroidRuntime"):
		return
	var android := Engine.get_singleton("AndroidRuntime")
	var a: Object = android.getActivity()
	var holder: Object = a.getGodot().getRenderView().getHolder()
	var s := get_window().size
	a.runOnUiThread(android.createRunnableFromGodotCallable(func(): holder.setFixedSize(s.x - 16, s.y - 10)))
	await get_tree().create_timer(1.0).timeout
	a.runOnUiThread(android.createRunnableFromGodotCallable(func(): holder.setSizeFromLayout()))
	print("CURE new screen buffers asked for")


func _draw() -> void:
	var k := size.y / 1080.0
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(k, k))
	var font := ThemeDB.fallback_font
	draw_rect(Rect2(420, 130, 960, 110 + results.size() * 46), Color(0.05, 0.07, 0.12, 0.85))
	var what := "DONE, YOU CAN CLOSE THE GAME"
	if _step == "sink":
		what = "WAITING FOR IT TO SLOW DOWN"
	elif _step != "done":
		what = "TRYING: " + _name()
	draw_string(font, Vector2(450, 185), "SLOWDOWN TEST: " + what, HORIZONTAL_ALIGNMENT_LEFT, -1, 30)
	for i in results.size():
		var r: Array = results[i]
		draw_string(font, Vector2(450, 235 + i * 46), "%s:  %.0f before, %.0f at best, %.0f at the end" % r, HORIZONTAL_ALIGNMENT_LEFT, -1, 26)
