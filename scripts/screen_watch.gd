class_name ScreenWatch
extends Node
## Tablet only. The tablet gets slower and slower at showing finished pictures: they wait ever longer in a queue for the screen,
## and a game drops from 48 pictures a second to 10 in a few minutes, whatever it draws. Giving the screen new buffers (the memory
## the pictures wait in) cures it: 24 to 47, and steady for the three minutes it was watched (version 0.7, 2026-12-30).
## So this asks for new ones when a match starts, and whenever the speed has sunk. It can show as a short blink.
## No help: less to draw, a busy processor, a limit of 30 once it has slowed. Short full stops help for a few seconds.

const LOOK := 5.0          # seconds the speed is measured over
const SUNK := 0.75         # of the best speed since the last new buffers
const FINE := 55.0         # never needed above this
const GAP := 20.0          # at least this long between two tries; twice as long each time one didn't help
const GAP_MAX := 320.0

var asked := 0             # how often, for the tests and the log
var _gap := GAP
var _since := 0.0          # since the last new buffers
var _before := 0.0         # the speed when it last asked
var _best := 0.0
var _frames := 0
var _from := 0             # the real clock, in microseconds: `delta` never says more than 1/15 of a second


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	_from = Time.get_ticks_usec()


func _process(_delta: float) -> void:
	_frames += 1
	var t := (Time.get_ticks_usec() - _from) / 1000000.0
	if t >= LOOK:
		var speed := _frames / t
		_from = Time.get_ticks_usec()
		_frames = 0
		look(speed, t)


## Called every five seconds with the speed since the last time.
func look(speed: float, t: float) -> void:
	_since += t
	print("SPEED now %.1f FPS, new buffers %.0f s ago" % [speed, _since])
	if _since < LOOK * 1.5:
		return                     # the blink itself is in this one
	_best = maxf(_best, speed)
	if _before > 0.0:              # did the last try help?
		_gap = GAP if speed > _before * 1.15 else minf(_gap * 2.0, GAP_MAX)
		_before = 0.0
	if _since >= _gap and speed < FINE and speed < maxf(_best * SUNK, 26.0):
		_before = speed
		refresh()


## A new match: the screen is changing anyway, so nobody sees the blink.
func new_match() -> void:
	_gap = GAP
	_before = 0.0
	refresh()


## Android only makes new buffers when the size changes: a slightly smaller picture for a moment, then the full one again.
func refresh() -> void:
	asked += 1
	_since = 0.0
	_best = 0.0
	if not Engine.has_singleton("AndroidRuntime"):
		return
	var android := Engine.get_singleton("AndroidRuntime")
	var a: Object = android.getActivity()
	var holder: Object = a.getGodot().getRenderView().getHolder()
	var s := get_window().size
	a.runOnUiThread(android.createRunnableFromGodotCallable(func(): holder.setFixedSize(s.x - 16, s.y - 10)))
	await get_tree().create_timer(0.4).timeout
	a.runOnUiThread(android.createRunnableFromGodotCallable(func(): holder.setSizeFromLayout()))
	print("SPEED new screen buffers asked for")
