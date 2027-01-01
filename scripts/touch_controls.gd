class_name TouchControls
extends Control
## Buttons on the tablet's screen for player 1. Left thumb: a stick that appears where the thumb lands;
## push it well past its ring to sprint. Right thumb: drag anywhere to aim, also from a button, so FIRE
## (the blaster) or ROCKET can be held while aiming. player_input.gd reads it like a controller.

signal pause_pressed

const STICK_REST := Vector2(240, 800)     # from the left; everything is laid out for a 1080 high screen
const STICK_R := 120.0
const SPRINT_AT := 1.5                    # this many rings from the middle
## name: [middle, counted from the right edge, radius]
const BUTTONS := {
	"FIRE": [Vector2(-230, 800), 120.0],
	"JUMP": [Vector2(-455, 930), 85.0],
	"CROUCH": [Vector2(-90, 1000), 65.0],
	"DODGE L": [Vector2(-470, 700), 70.0],
	"DODGE R": [Vector2(-90, 600), 70.0],
	"RELOAD": [Vector2(-285, 575), 70.0],
	"ROCKET": [Vector2(-490, 500), 85.0],
}
const PAUSE := Rect2(170, 20, 80, 66)     # from the middle of the screen, next to the clock

var move := Vector2.ZERO                  # x = right, y = forward
var sprint := false
var left_word := "ROCKET"                 # what the left side's button says
var right_word := "FIRE"                  # and the right side's
var _drag := Vector2.ZERO                 # aiming since the last take_look()
var _held := {}                           # finger -> "STICK", "AIM", "PAUSE" or a button
var _tapped := {}                         # buttons pressed since they were last asked about
var _from := STICK_REST                   # the middle of the stick
var _thumb := Vector2.ZERO                # from there


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visibility_changed.connect(let_go)


func _k() -> float:
	return maxf(size.y / 1080.0, 0.1)


## Forget every finger, when the game pauses or ends.
func let_go() -> void:
	_held.clear()
	_tapped.clear()
	_drag = Vector2.ZERO
	_stick_off()


func _stick_off() -> void:
	move = Vector2.ZERO
	sprint = false
	_from = STICK_REST
	_thumb = Vector2.ZERO
	queue_redraw()


## Held down now, or tapped so quickly that nobody had asked yet.
func pressed(what: String) -> bool:
	var tap: bool = _tapped.get(what, false)
	_tapped.erase(what)
	return tap or what in _held.values()


## Degrees to turn since the last time (x = right, y = up).
func take_look() -> Vector2:
	var d := Vector2(_drag.x, -_drag.y) * Tuning.TOUCH_SPEED
	_drag = Vector2.ZERO
	return d


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		var at: Vector2 = event.position / _k()
		if event.pressed and not event.canceled:
			_down(event.index, at)
		else:
			_up(event.index)
	elif event is InputEventScreenDrag and event.index in _held:
		if _held[event.index] == "STICK":
			_push(event.position / _k() - _from)
		elif _held[event.index] != "PAUSE":
			_drag += event.relative / _k()


func _down(finger: int, at: Vector2) -> void:
	var w := size.x / _k()
	var what := "AIM"
	if Rect2(PAUSE.position + Vector2(w / 2.0, 0), PAUSE.size).grow(20).has_point(at):
		what = "PAUSE"
	elif at.x < w * 0.45:
		if "STICK" in _held.values():
			return
		what = "STICK"
		_from = at
		_push(Vector2.ZERO)
	else:
		for b in BUTTONS:
			if at.distance_to(BUTTONS[b][0] + Vector2(w, 0)) < BUTTONS[b][1] * 1.12:
				what = b
				_tapped[b] = true
	_held[finger] = what
	queue_redraw()


func _up(finger: int) -> void:
	var what: String = _held.get(finger, "")
	_held.erase(finger)
	if what == "STICK":
		_stick_off()
	elif what == "PAUSE":
		pause_pressed.emit()
	queue_redraw()


func _push(to: Vector2) -> void:
	_thumb = to
	var v := to / STICK_R
	var dead := Tuning.STICK_DEADZONE
	var l := v.length()
	move = Vector2.ZERO if l <= dead else Vector2(v.x, -v.y) / l * minf((l - dead) / (1.0 - dead), 1.0)
	sprint = l > SPRINT_AT
	queue_redraw()


func _draw() -> void:
	var k := _k()
	var w := size.x / k
	var font := ThemeDB.fallback_font
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(k, k))
	draw_circle(_from, STICK_R, Color(0.05, 0.07, 0.12, 0.35))
	draw_arc(_from, STICK_R, 0, TAU, 48, Color(1, 1, 1, 0.5), 4.0)
	draw_arc(_from, STICK_R * SPRINT_AT, -PI * 0.75, -PI * 0.25, 24, Color("6fe0c8") if sprint else Color(1, 1, 1, 0.35), 8.0)
	_word(font, "SPRINT", _from - Vector2(0, STICK_R * SPRINT_AT + 24), 22)
	draw_circle(_from + _thumb.limit_length(STICK_R * SPRINT_AT), 52.0, Color(1, 1, 1, 0.55))
	for b in BUTTONS:
		var at: Vector2 = BUTTONS[b][0] + Vector2(w, 0)
		var r: float = BUTTONS[b][1]
		var held: bool = b in _held.values()
		draw_circle(at, r, Color(1.0, 0.55, 0.2, 0.55 if held else 0.35) if b in ["FIRE", "ROCKET"] else Color(0.05, 0.07, 0.12, 0.7 if held else 0.4))
		draw_arc(at, r, 0, TAU, 48, Color(1, 1, 1, 0.9 if held else 0.55), 4.0)
		if b.begins_with("DODGE"):
			var s := -1.0 if b.ends_with("L") else 1.0
			draw_colored_polygon([at + Vector2(s * 34, -10), at + Vector2(-s * 14, -38), at + Vector2(-s * 14, 18)], Color.WHITE)
			_word(font, "DODGE", at + Vector2(0, 42), 20)
		else:
			_word(font, left_word if b == "ROCKET" else (right_word if b == "FIRE" else b), at + Vector2(0, 10), 34 if b == "FIRE" else (26 if b in ["JUMP", "ROCKET"] else 22))
	var p := Rect2(PAUSE.position + Vector2(w / 2.0, 0), PAUSE.size)
	draw_rect(p, Color(0.05, 0.07, 0.12, 0.88))
	for x in [26, 44]:
		draw_rect(Rect2(p.position + Vector2(x, 17), Vector2(10, 32)), Color.WHITE)


func _word(font: Font, text: String, at: Vector2, high: int) -> void:
	draw_string_outline(font, at - Vector2(100, 0), text, HORIZONTAL_ALIGNMENT_CENTER, 200, high, 6, Color(0, 0, 0, 0.6))
	draw_string(font, at - Vector2(100, 0), text, HORIZONTAL_ALIGNMENT_CENTER, 200, high)
