class_name Settings
extends RefCounted
## Choices the players make that are remembered next time. Tests point `path` at a test file.

static var path := "user://settings.cfg"
static var invert_y := [true, true]     # per player: pushing the stick up looks down


static func read() -> void:
	invert_y = [true, true]
	var f := ConfigFile.new()
	if f.load(path) != OK:
		return
	for i in 2:
		invert_y[i] = bool(f.get_value("aim", "invert_y_p%d" % (i + 1), true))


static func write() -> void:
	var f := ConfigFile.new()
	for i in 2:
		f.set_value("aim", "invert_y_p%d" % (i + 1), invert_y[i])
	f.save(path)
