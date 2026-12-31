class_name PlayerInput
extends RefCounted
## What one player is pressing. Each player has a controller, the keyboard and mouse, or both.
## Each trigger works the weapon on its own side of the mech: the blaster is on the right, the rocket pod on the left.
##   Controller: left stick moves, right stick aims, RT fires the blaster, LT fires a rocket, A jumps, LB and RB dodge
##               left and right, B crouches and stands up again, X reloads. Click the left stick to sprint: it keeps
##               sprinting until the stick is let go, the boost runs out or it is clicked again.
##   Keyboard:   WASD moves, mouse aims, left button fires the blaster, right button fires a rocket, Space jumps,
##               hold Shift to sprint, Q and E dodge left and right, C crouches, R reloads.

const NO_PAD := -1

var pad := NO_PAD              # controller number
var keyboard := false
var touch: TouchControls = null   # the buttons on a tablet's screen, or null
var invert_y := false          # pushing up looks down
var look_speed := 1.0          # look sensitivity: 2 turns twice as fast, for the stick and the mouse
var aim_help := 0              # a row of Tuning.AIM_HELPS
var scripted := false          # tests set the values below themselves

var move := Vector2.ZERO       # x = right, y = forward
var fire := false              # the right side: the blaster
var fire2 := false             # the left side: the rocket pod
var jump := false              # true for one tick when jump is pressed
var sprint := false            # held
var dodge := 0                 # -1 (left) or 1 (right) for one tick when that dodge button is pressed
var duck := false              # true for one tick when crouch is pressed
var reload := false            # true for one tick when reload is pressed
var mouse := Vector2.ZERO      # mouse movement since the last look()
var used_mouse := false        # the last aiming was done with the mouse (no aim assist)
var _run_on := false           # sprinting since the left stick was clicked
var _click_held := false
var _jump_held := false
var _duck_held := false
var _reload_held := false
var _left_held := false
var _right_held := false


## Called once every physics tick.
func poll() -> void:
	if scripted:
		return
	var m := Vector2.ZERO
	var f := false
	var f2 := false
	var j := false
	var r := false
	var c := false
	var l := false
	var dl := false
	var dr := false
	if pad != NO_PAD:
		m = _stick(JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y)
		m.y = -m.y
		f = Input.get_joy_axis(pad, JOY_AXIS_TRIGGER_RIGHT) > 0.35
		j = Input.is_joy_button_pressed(pad, JOY_BUTTON_A)
		f2 = Input.get_joy_axis(pad, JOY_AXIS_TRIGGER_LEFT) > 0.35
		var click := Input.is_joy_button_pressed(pad, JOY_BUTTON_LEFT_STICK)
		if click and not _click_held:
			_run_on = not _run_on
		_click_held = click
		if m.length() < 0.3:
			_run_on = false
		r = _run_on
		c = Input.is_joy_button_pressed(pad, JOY_BUTTON_B)
		l = Input.is_joy_button_pressed(pad, JOY_BUTTON_X)
		dl = Input.is_joy_button_pressed(pad, JOY_BUTTON_LEFT_SHOULDER)
		dr = Input.is_joy_button_pressed(pad, JOY_BUTTON_RIGHT_SHOULDER)
	if keyboard:
		m.x += float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
		m.y += float(Input.is_physical_key_pressed(KEY_W)) - float(Input.is_physical_key_pressed(KEY_S))
		f = f or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
		f2 = f2 or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
		j = j or Input.is_physical_key_pressed(KEY_SPACE)
		r = r or Input.is_physical_key_pressed(KEY_SHIFT)
		c = c or Input.is_physical_key_pressed(KEY_C)
		l = l or Input.is_physical_key_pressed(KEY_R)
		dl = dl or Input.is_physical_key_pressed(KEY_Q)
		dr = dr or Input.is_physical_key_pressed(KEY_E)
	if touch:
		m += touch.move
		f = f or touch.pressed("FIRE")
		f2 = f2 or touch.pressed("ROCKET")
		j = j or touch.pressed("JUMP")
		r = r or touch.sprint
		c = c or touch.pressed("CROUCH")
		l = l or touch.pressed("RELOAD")
		dl = dl or touch.pressed("DODGE L")
		dr = dr or touch.pressed("DODGE R")
	move = m.limit_length(1.0)
	fire = f
	fire2 = f2
	jump = j and not _jump_held
	_jump_held = j
	sprint = r
	duck = c and not _duck_held
	_duck_held = c
	reload = l and not _reload_held
	_reload_held = l
	dodge = int(dr and not _right_held) - int(dl and not _left_held)
	_left_held = dl
	_right_held = dr


## How far to turn this frame, in degrees (x = right, y = up). `slow` is the aim assist.
func look(delta: float, slow: float) -> Vector2:
	var out := Vector2.ZERO
	if pad != NO_PAD and not scripted:
		var s := _stick(JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y)
		if s != Vector2.ZERO:
			used_mouse = false
			s = s.normalized() * pow(s.length(), Tuning.STICK_CURVE)
			out = Vector2(s.x, -s.y) * Tuning.TURN_SPEED * delta * slow
	if touch and not scripted:
		var t := touch.take_look()
		if t != Vector2.ZERO:
			used_mouse = false     # a thumb gets the same aim assist as a stick
			out += t * slow
	if mouse != Vector2.ZERO:
		used_mouse = true
		out += Vector2(mouse.x, -mouse.y) * Tuning.MOUSE_SPEED
		mouse = Vector2.ZERO
	out *= look_speed
	return Vector2(out.x, -out.y) if invert_y else out


## The aim assist to use now: none while aiming with the mouse.
func assist() -> Dictionary:
	return Tuning.AIM_HELPS[0 if used_mouse else aim_help]


## The boost ran out: a sprint started with a click of the stick is over, and needs another click.
func sprint_off() -> void:
	_run_on = false


## What to press to reload, for the display.
func reload_button() -> String:
	return "RELOAD" if touch else "X" if pad != NO_PAD else "R"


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
