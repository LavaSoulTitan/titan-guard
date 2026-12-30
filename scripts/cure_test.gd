class_name CureTest
extends Control
## Tablet only. A few minutes into any game the tablet draws fewer and fewer pictures a second (60 down to 10), whatever is
## drawn. This plays a fight by itself until that has happened, then tries one possible cure after another and shows which
## brings the speed back. Nothing here changes how the game is normally played, and all of it is undone afterwards.

const SINK_MIN := 60.0     # seconds
const SINK_MAX := 180.0
const SUNK := 26.0         # pictures a second that count as slowed down
const ON := 25.0           # how long each cure is tried, then left out again
const OFF := 15.0
const CURES := ["ASK THE SCREEN FOR 60", "STEADY POWER MODE", "BUSY PROCESSOR", "RULES 60 TIMES A SECOND", "NO 3D", "FIVE SECONDS OF REST"]
const HOLD := 90.0         # last, after the rest: does a limit of 30 hold steady?

var main: Node
var results: Array = []    # [name, pictures a second before, while it is on, after]
var hurry := 1.0           # tests go through it faster
var _step := "sink"        # sink, on, off, hold, done
var _cure := 0
var _t := 0.0
var _log_in := 0.0
var _gaps: Array = []      # the last ten seconds of [when, how long]
var _now := 0.0
var _busy := false
var _threads: Array = []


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
	_t += delta * hurry
	_now += delta
	_gaps.append(_now)
	while _now - _gaps[0] > 10.0 / hurry:
		_gaps.remove_at(0)
	_log_in -= delta
	if _log_in <= 0.0:
		_log_in = 5.0
		print("CURE now %.1f FPS, %s %s" % [speed(), _step, CURES[_cure] if _step in ["on", "off"] else ""])
		queue_redraw()
	match _step:
		"sink":
			if (_t > SINK_MIN and speed() < SUNK) or _t > SINK_MAX:
				if _cure < CURES.size():
					results.append([CURES[_cure], speed(), 0.0, 0.0])
					_go("on")
				else:
					_go("done")
		"on":
			if _t > ON:
				results[-1][2] = speed()
				_go("off")
		"off":
			if _t > OFF:
				results[-1][3] = speed()
				print("CURE %s: %.1f before, %.1f with it, %.1f after" % results[-1])
				_cure += 1
				if _cure == CURES.size():
					_go("hold")
				else:
					_go("sink")
					_t = SINK_MIN if speed() < SUNK else SINK_MAX - 60.0     # if it is fast again, a minute to slow down
		"hold":
			if _t > HOLD:
				results.append(["THEN NEVER MORE THAN 30", results[-1][3], speed(), 0.0])
				print("CURE limit of 30: %.1f before, %.1f with it" % [results[-1][1], results[-1][2]])
				_go("done")


## Pictures a second over the last ten seconds.
func speed() -> float:
	return (_gaps.size() - 1) / maxf(_gaps[-1] - _gaps[0], 0.001) if _gaps.size() > 1 else 0.0


func _go(step: String) -> void:
	_step = step
	_t = 0.0
	_undo()
	if step == "hold":
		Engine.max_fps = 30
	elif step == "on":
		match CURES[_cure]:
			"ASK THE SCREEN FOR 60":
				_ask(60.0)
			"STEADY POWER MODE":
				_steady(true)
			"BUSY PROCESSOR":
				_busy = true
				for i in 2:
					var t := Thread.new()
					t.start(_spin)
					_threads.append(t)
			"RULES 60 TIMES A SECOND":
				Engine.physics_ticks_per_second = 60
			"NO 3D":
				get_viewport().disable_3d = true
			"FIVE SECONDS OF REST":
				RenderingServer.render_loop_enabled = false
				get_tree().create_timer(5.0 / hurry).timeout.connect(func(): RenderingServer.render_loop_enabled = true)
	queue_redraw()


func _undo() -> void:
	_busy = false
	for t: Thread in _threads:
		t.wait_to_finish()
	_threads.clear()
	Engine.max_fps = 0
	Engine.physics_ticks_per_second = 120
	RenderingServer.render_loop_enabled = true
	if is_inside_tree():
		get_viewport().disable_3d = false
	if _cure < CURES.size() and _step != "on":
		match CURES[_cure]:
			"ASK THE SCREEN FOR 60":
				_ask(0.0)
			"STEADY POWER MODE":
				_steady(false)


func _exit_tree() -> void:
	_step = "done"
	_undo()


func _spin() -> void:
	while _busy:
		pass


## Android's own switches, asked for through its Java side. Not every tablet has them; the log says what happened.
func _activity() -> Object:
	return Engine.get_singleton("AndroidRuntime").getActivity() if Engine.has_singleton("AndroidRuntime") else null


func _ask(rate: float) -> void:
	var a := _activity()
	if a:
		a.getGodot().getRenderView().getHolder().getSurface().setFrameRate(rate, 0)
		print("CURE asked the screen for ", rate)


func _steady(yes: bool) -> void:
	var a := _activity()
	if a:
		print("CURE steady power mode ", yes, ", the tablet has it: ", a.getSystemService("power").isSustainedPerformanceModeSupported())
		var window: Object = a.getWindow()
		a.runOnUiThread(Engine.get_singleton("AndroidRuntime").createRunnableFromGodotCallable(func(): window.setSustainedPerformanceMode(yes)))


func _draw() -> void:
	var k := size.y / 1080.0
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(k, k))
	var font := ThemeDB.fallback_font
	draw_rect(Rect2(420, 130, 900, 110 + results.size() * 46), Color(0.05, 0.07, 0.12, 0.85))
	var what: String = {"sink": "WAITING FOR IT TO SLOW DOWN", "on": "TRYING: " + CURES[mini(_cure, CURES.size() - 1)], "off": "AND WITHOUT IT AGAIN",
		"hold": "TRYING: NEVER MORE THAN 30", "done": "DONE, YOU CAN CLOSE THE GAME"}[_step]
	draw_string(font, Vector2(450, 185), "SLOWDOWN TEST: " + what, HORIZONTAL_ALIGNMENT_LEFT, -1, 30)
	for i in results.size():
		var r: Array = results[i]
		draw_string(font, Vector2(450, 235 + i * 46), "%s:  %.0f, with it %.0f, after %.0f" % r, HORIZONTAL_ALIGNMENT_LEFT, -1, 26)
