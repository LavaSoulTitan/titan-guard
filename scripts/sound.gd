class_name Sound
extends Node
## Plays the sound effects in audio/ (made by tools/make_audio.gd).
## Both players share the speakers, so a sound's loudness depends on how far it is from
## the NEAREST player's mech, not on which half of the screen it is on.

const VOICES := 20
const NEAR := 10.0          # full loudness up to this many metres
const LEVELS := {"jump": -5.0, "land": -2.0, "dodge": -6.0, "step": -15.0, "track": -19.0, "shot": -8.5, "hit": -4.0,
	"hit_cover": -15.0, "reload": -9.0, "loaded": -8.0, "empty": -12.0, "knock_out": 0.0, "count": -8.0, "go": -8.0,
	"round_won": -8.0, "draw": -8.0, "click": -12.0, "rocket": -7.0, "explosion": 0.0, "crate_break": -4.0,
	"reboot": -4.0, "hammer_swing": -8.0, "hammer_hit": -1.0,
	"bash_metal": -3.0, "bash_stone": -4.0, "bash_plate": -4.0, "tap_metal": -10.0, "tap_stone": -11.0, "tap_plate": -11.0,
	"scrape_metal": -12.0, "scrape_stone": -13.0, "scrape_plate": -13.0}
const TAKES := {"step": 3, "track": 4, "shot": 2}      # these have more than one recording

var listeners: Array = []   # the players' mechs
var played := {}            # how often each sound was played (for the tests)
var _voices := []
var _files := {}


func _ready() -> void:
	for s in LEVELS:
		_files[s] = []
		if s in TAKES:
			for i in TAKES[s]:
				_files[s].append(load("res://audio/%s_%d.wav" % [s, i + 1]))
		else:
			_files[s].append(load("res://audio/%s.wav" % s))
	# Sounds in the arena go through a little echo, so they sit in a big open space.
	# Menu and match sounds stay dry. A limiter stops a busy fight from crackling.
	if AudioServer.get_bus_index("Arena") < 0:
		AudioServer.add_bus()
		var bus := AudioServer.bus_count - 1
		AudioServer.set_bus_name(bus, "Arena")
		var echo := AudioEffectReverb.new()
		echo.room_size = 0.5
		echo.damping = 0.6
		echo.wet = 0.16
		echo.dry = 1.0
		echo.hipass = 0.25
		AudioServer.add_bus_effect(bus, echo)
		AudioServer.add_bus_effect(0, AudioEffectHardLimiter.new())
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_voices.append(p)
	set_volume()


## The players' own SOUND setting.
func set_volume() -> void:
	var v: float = Settings.VOLUMES[Settings.volume][1]
	AudioServer.set_bus_mute(0, v <= 0.0)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(v, 0.001)))


func play(what: String, db := 0.0, wobble := 0.0, bus := &"Master") -> void:
	played[what] = played.get(what, 0) + 1
	for p: AudioStreamPlayer in _voices:
		if not p.playing:
			p.stream = _files[what].pick_random()
			p.volume_db = LEVELS[what] + db
			p.bus = bus
			p.pitch_scale = randf_range(1.0 - wobble, 1.0 + wobble)
			p.play()
			return


## A sound somewhere in the arena. strength: 0 to 1.
func play_at(what: String, at: Vector3, strength := 1.0) -> void:
	var far := INF
	for m in listeners:
		far = minf(far, m.global_position.distance_to(at))
	var db := linear_to_db(maxf(strength, 0.05)) - 26.0 * log(maxf(far, NEAR) / NEAR) / log(10.0)
	if db > -30.0:
		play(what, db, 0.06, &"Arena")
