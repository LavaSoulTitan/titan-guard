class_name Settings
extends RefCounted
## Choices the players make that are remembered next time. Tests point `path` at a test file.

const VOLUMES := [["LOUD", 1.0], ["MEDIUM", 0.5], ["QUIET", 0.2], ["OFF", 0.0]]

static var path := "user://settings.cfg"
static var invert_y := [true, true]     # per player: pushing the stick up looks down
static var look_speed := [1.0, 1.0]     # per player: look sensitivity, Tuning.LOOK_MIN to LOOK_MAX
static var aim_help := [1, 1]           # per player: a row of Tuning.AIM_HELPS
static var mech := [0, 0]               # per player: a row of Mech.KINDS
static var left := [0, 0]               # per player: a row of Mech.PARTS, what is on the mech's left side
static var right := [3, 3]              # and on its right side
static var volume := 0                  # a row of VOLUMES
static var opponents := 1               # computer mechs in a 1 player match (1 to 3)
static var challengers := 2             # how many play a challenge (1 or 2; the tablet always has 1)
static var skill := 0                   # a row of Tuning.SKILLS
static var picture := 1                 # a row of Tablet.PICTURES (only used on the tablet)
static var effects := 1                 # a row of Blasts.LEVELS: how much smoke, wreckage and light a blast makes


static func read() -> void:
	invert_y = [true, true]
	look_speed = [1.0, 1.0]
	aim_help = [1, 1]
	mech = [0, 0]
	left = [0, 0]
	right = [3, 3]
	volume = 0
	opponents = 1
	challengers = 2
	skill = 0
	picture = 1
	effects = 0 if Tablet.on else Blasts.choices() - 1      # the tablet starts on the lightest, a PC on the richest
	var f := ConfigFile.new()
	if f.load(path) != OK:
		return
	volume = clampi(int(f.get_value("sound", "volume", 0)), 0, VOLUMES.size() - 1)
	opponents = clampi(int(f.get_value("computer", "opponents", 1)), 1, 3)
	challengers = clampi(int(f.get_value("challenge", "players", 2)), 1, 2)
	skill = clampi(int(f.get_value("computer", "skill", 0)), 0, Tuning.SKILLS.size() - 1)
	picture = clampi(int(f.get_value("tablet", "picture", 1)), 0, Tablet.PICTURES.size() - 1)
	effects = clampi(int(f.get_value("picture", "effects", effects)), 0, Blasts.choices() - 1)
	for i in 2:
		invert_y[i] = bool(f.get_value("aim", "invert_y_p%d" % (i + 1), true))
		mech[i] = clampi(int(f.get_value("mechs", "p%d" % (i + 1), 0)), 0, Mech.KINDS.size() - 1)
		left[i] = clampi(int(f.get_value("mechs", "left_p%d" % (i + 1), 0)), 0, Mech.PARTS.size() - 1)
		right[i] = clampi(int(f.get_value("mechs", "right_p%d" % (i + 1), 3)), 0, Mech.PARTS.size() - 1)
		aim_help[i] = clampi(int(f.get_value("aim", "assist_p%d" % (i + 1), 1)), 0, Tuning.AIM_HELPS.size() - 1)
		look_speed[i] = clampf(float(f.get_value("aim", "look_speed_p%d" % (i + 1), 1.0)), Tuning.LOOK_MIN, Tuning.LOOK_MAX)


static func write() -> void:
	var f := ConfigFile.new()
	for i in 2:
		f.set_value("aim", "invert_y_p%d" % (i + 1), invert_y[i])
		f.set_value("aim", "look_speed_p%d" % (i + 1), look_speed[i])
		f.set_value("aim", "assist_p%d" % (i + 1), aim_help[i])
		f.set_value("mechs", "p%d" % (i + 1), mech[i])
		f.set_value("mechs", "left_p%d" % (i + 1), left[i])
		f.set_value("mechs", "right_p%d" % (i + 1), right[i])
	f.set_value("sound", "volume", volume)
	f.set_value("computer", "opponents", opponents)
	f.set_value("computer", "skill", skill)
	f.set_value("challenge", "players", challengers)
	f.set_value("tablet", "picture", picture)
	f.set_value("picture", "effects", effects)
	f.save(path)
