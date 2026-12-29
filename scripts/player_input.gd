class_name PlayerInput
extends RefCounted
## What one player is pressing. Each player has a controller, the keyboard and mouse, or both.
##   Controller: left stick moves, right stick aims, RT fires, A jumps, LT sprints, B dodges.
##   Keyboard:   WASD moves, mouse aims, left button fires, Space jumps, Shift sprints, right button dodges.

const NO_PAD := -1

var pad := NO_PAD              # controller number
var keyboard := false
var invert_y := false          # pushing up looks down
var scripted := false          # tests set the values below themselves

var move := Vector2.ZERO       # x = right, y = forward
var fire := false
var jump := false              # true for one tick when jump is pressed
var sprint := false            # held
var dodge := false             # true for one tick when dodge is pressed
var mouse := Vector2.ZERO      # mouse movement since the last look()
var used_mouse := false        # the last aiming was done with the mouse (no aim help)
var _jump_held := false
var _dodge_held := false


## Called once every physics tick.
func poll() -> void:
	if scripted:
		return
	var m := Vector2.ZERO
	var f := false
	var j := false
	var r := false
	var d := false
	if pad != NO_PAD:
		m = _stick(JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y)
		m.y = -m.y
		f = Input.get_joy_axis(pad, JOY_AXIS_TRIGGER_RIGHT) > 0.35
		j = Input.is_joy_button_pressed(pad, JOY_BUTTON_A)
		r = Input.get_joy_axis(pad, JOY_AXIS_TRIGGER_LEFT) > 0.35
		d = Input.is_joy_button_pressed(pad, JOY_BUTTON_B)
	if keyboard:
		m.x += float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
		m.y += float(Input.is_physical_key_pressed(KEY_W)) - float(Input.is_physical_key_pressed(KEY_S))
		f = f or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
		j = j or Input.is_physical_key_pressed(KEY_SPACE)
		r = r or Input.is_physical_key_pressed(KEY_SHIFT)
		d = d or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	move = m.limit_length(1.0)
	fire = f
	jump = j and not _jump_held
	_jump_held = j
	sprint = r
	dodge = d and not _dodge_held
	_dodge_held = d


## How far to turn this frame, in degrees (x = right, y = up). `slow` is the aim help.
func look(delta: float, slow: float) -> Vector2:
	var out := Vector2.ZERO
	if pad != NO_PAD and not scripted:
		var s := _stick(JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y)
		if s != Vector2.ZERO:
			used_mouse = false
			s = s.normalized() * pow(s.length(), Tuning.STICK_CURVE)
			out = Vector2(s.x, -s.y) * Tuning.TURN_SPEED * delta * slow
	if mouse != Vector2.ZERO:
		used_mouse = true
		out += Vector2(mouse.x, -mouse.y) * Tuning.MOUSE_SPEED
		mouse = Vector2.ZERO
	return Vector2(out.x, -out.y) if invert_y else out


func rumble(weak: float, strong: float, time: float) -> void:
	if pad != NO_PAD and not scripted:
		Input.start_joy_vibration(pad, weak, strong, time)


## A stick with a round dead zone, so a worn stick doesn't drift.
func _stick(ax: JoyAxis, ay: JoyAxis) -> Vector2:
	var v := Vector2(Input.get_joy_axis(pad, ax), Input.get_joy_axis(pad, ay))
	var l := v.length()
	if l <= Tuning.STICK_DEADZONE:
		return Vector2.ZERO
	return v / l * minf((l - Tuning.STICK_DEADZONE) / (1.0 - Tuning.STICK_DEADZONE), 1.0)
