extends SceneTree
## Makes every sound effect in audio/ from maths, so all of them are our own. Run:
##   godot --headless --path . --quit-after 600 -s tools/make_audio.gd
##   godot --headless --path . --import
## Change a recipe here and run it again; never edit the .wav files by hand.

const RATE := 44100

var _r := RandomNumberGenerator.new()


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("res://audio")
	# The brief from the parent: not arcade-like. Feel, energy and impact. So no beeps, zaps or
	# tunes: every sound is built from thumps, struck metal, air and grit.

	# take-off: the legs shove tons of metal off the floor
	make("jump", 0.7, func(b: Buf):
		tone(b, 0.0, 0.3, 110, 42, 0.8, 10.0)             # the shove
		metal(b, 0.0, 0.25, 140, 0.5, 16.0)               # pistons slamming out
		noise(b, 0.0, 0.5, 5000, 1200, 1.0, 9.0, 800.0)   # a blast of air
		band(b, 0.0, 0.3, 450, 1.2, 2.4, 12.0)            # feet scraping
		tone(b, 0.0, 0.14, 330, 130, 0.7, 20.0))
	# a dodge: a short, hard shove and a burst of air, lighter than a jump
	make("dodge", 0.45, func(b: Buf):
		tone(b, 0.0, 0.18, 130, 48, 0.9, 16.0)
		noise(b, 0.0, 0.35, 6000, 1500, 1.1, 12.0, 700.0)
		band(b, 0.0, 0.2, 420, 1.2, 2.2, 16.0)
		metal(b, 0.0, 0.16, 150, 0.35, 22.0, 5, 1.0))
	# landing: a deep boom, plates clanging, rubble settling
	make("land", 1.2, func(b: Buf):
		tone(b, 0.0, 0.9, 80, 30, 1.2, 5.5)
		tone(b, 0.0, 0.2, 300, 110, 1.0, 14.0)
		band(b, 0.0, 0.3, 520, 1.3, 2.4, 11.0)
		noise(b, 0.0, 0.05, 9000, 3000, 0.9, 50.0)
		noise(b, 0.0, 0.5, 2600, 300, 1.6, 8.0)
		metal(b, 0.005, 0.8, 95, 0.75, 6.0)
		metal(b, 0.09, 0.4, 310, 0.18, 12.0)
		rubble(b, 0.14, 10, 0.16))
	# a footstep: a heavy thud, a dull clank from a thick foot plate, a breath of hydraulics.
	# (The parent found the first one tinny: keep the clank low and short.)
	for v in 3:
		make("step_%d" % (v + 1), 0.34, func(b: Buf):
			tone(b, 0.0, 0.24, 96 - v * 7, 40, 1.1, 16.0)
			tone(b, 0.0, 0.08, 230, 90, 0.5, 34.0)
			noise(b, 0.0, 0.12, 1200, 250, 1.5, 26.0)
			band(b, 0.0, 0.1, 300 + v * 25, 1.3, 1.3, 30.0)
			metal(b, 0.0, 0.18, 104 + v * 9, 0.4, 20.0, 5, 1.2)
			noise(b, 0.08, 0.2, 4500, 2500, 0.07, 16.0, 1500.0))
	# Tanker's treads: ONE heavy plate coming down on steel. It is played again for every few links that go round, so
	# the clatter keeps time with the speed. A sharp start and a short struck-steel ring make each one clear (the parent
	# found the first, a rumble with dull clacks, indistinct); the thud under it keeps it deep, never tinny.
	for v in 4:
		make("track_%d" % (v + 1), 0.2, func(b: Buf):
			noise(b, 0.0, 0.014, 3600, 1400, 0.9, 150.0)            # the start: plate meets steel
			tone(b, 0.0, 0.16, 72 - v * 4, 42, 0.9, 19.0)            # its weight
			tone(b, 0.0, 0.07, 270 + v * 14, 120, 0.55, 44.0)        # the knock
			band(b, 0.0, 0.1, 540 + v * 45, 1.4, 0.8, 32.0)          # grit
			metal(b, 0.0, 0.16, 300 + v * 37, 0.5, 34.0, 5, 1.0))    # the ring of a thick plate, soon gone
	# the blaster: a crack, a hard punch in the chest, a bark, and a short tail
	for v in 2:
		make("shot_%d" % (v + 1), 0.42, func(b: Buf):
			noise(b, 0.0, 0.03, 12000, 6000, 1.4, 90.0)
			tone(b, 0.0, 0.16, 190, 50, 1.5, 17.0)              # the punch
			tone(b, 0.0, 0.08, 480, 150, 1.0, 30.0)             # its knock
			band(b, 0.0, 0.16, 620 + v * 50, 1.5, 3.4, 22.0)    # the bark
			metal(b, 0.0, 0.08, 800 + v * 60, 0.15, 45.0)       # the breech
			noise(b, 0.0, 0.22, 7000, 2500, 0.25, 14.0, 2500.0) # hot air
			noise(b, 0.02, 0.38, 1300, 250, 0.6, 10.0))
	# a shot landing on armour: the clear ring of the first version, which tells you that you hit
	# (the parent asked for it back after playing: the deeper one was too dull), over a low slam.
	make("hit", 0.6, func(b: Buf):
		noise(b, 0.0, 0.03, 10000, 4000, 1.0, 80.0)
		metal(b, 0.0, 0.55, 330, 0.8, 8.0, 11)                # the ring
		tone(b, 0.0, 0.16, 180, 55, 0.9, 18.0)                # the slam
		noise(b, 0.01, 0.2, 9000, 4000, 0.22, 20.0, 3000.0))  # sparks
	# a shot landing on cover: dull, with grit
	make("hit_cover", 0.25, func(b: Buf):
		noise(b, 0.0, 0.2, 2200, 400, 1.0, 22.0)
		tone(b, 0.0, 0.1, 140, 70, 0.7, 28.0)
		band(b, 0.02, 0.2, 1200, 2.0, 0.3, 20.0))
	# a rocket leaving its pod: a thump, then a roar of flame that rises as it goes
	make("rocket", 1.0, func(b: Buf):
		tone(b, 0.0, 0.18, 170, 60, 1.1, 16.0)
		noise(b, 0.0, 0.04, 9000, 3000, 0.8, 70.0)
		noise(b, 0.0, 0.95, 900, 4200, 1.3, 3.6, 300.0)
		band(b, 0.03, 0.9, 700, 1.4, 1.2, 4.5)
		metal(b, 0.0, 0.12, 260, 0.3, 30.0, 5, 1.0))
	# a rocket blowing up: a crack, a boom you feel in the chest, a long roar, and bits raining down
	make("explosion", 2.4, func(b: Buf):
		noise(b, 0.0, 0.05, 12000, 4000, 1.2, 55.0)
		tone(b, 0.0, 1.7, 72, 24, 1.7, 3.0)
		tone(b, 0.0, 0.35, 170, 50, 1.2, 9.0)
		noise(b, 0.0, 1.9, 2600, 120, 1.9, 3.2)
		band(b, 0.0, 0.7, 300, 1.2, 2.2, 6.0)
		metal(b, 0.08, 0.9, 105, 0.4, 5.0)
		rubble(b, 0.5, 18, 0.18))
	# a crate smashed open: plate tearing and crunching, then pieces clattering over the deck
	make("crate_break", 1.3, func(b: Buf):
		noise(b, 0.0, 0.03, 9000, 3000, 0.9, 80.0)
		metal(b, 0.0, 0.8, 170, 0.9, 6.5, 11)
		tone(b, 0.0, 0.22, 140, 48, 1.0, 14.0)
		noise(b, 0.0, 0.35, 3500, 500, 1.3, 11.0)
		band(b, 0.02, 0.3, 900, 1.6, 1.0, 12.0)
		metal(b, 0.14, 0.5, 430, 0.3, 10.0)
		metal(b, 0.31, 0.4, 610, 0.2, 13.0)
		rubble(b, 0.25, 12, 0.2))
	# the hammer going up and coming over: hydraulics straining, then a rush of air
	make("hammer_swing", 0.7, func(b: Buf):
		band(b, 0.0, 0.34, 300, 1.5, 0.9, 5.0)
		tone(b, 0.0, 0.3, 70, 120, 0.5, 6.0)
		metal(b, 0.0, 0.2, 180, 0.25, 18.0, 5, 1.0)
		noise(b, 0.3, 0.38, 1200, 5200, 1.3, 9.0, 400.0)
		tone(b, 0.32, 0.25, 150, 60, 0.6, 12.0))
	# and landing: tons of steel on steel. A crack, a boom in the chest, a plate that rings on, bits falling
	make("hammer_hit", 1.4, func(b: Buf):
		noise(b, 0.0, 0.04, 10000, 3000, 1.1, 65.0)
		tone(b, 0.0, 0.9, 78, 30, 1.6, 5.0)
		tone(b, 0.0, 0.25, 210, 70, 1.1, 12.0)
		metal(b, 0.0, 1.2, 118, 1.0, 4.5, 9)
		metal(b, 0.01, 0.6, 330, 0.35, 9.0)
		band(b, 0.0, 0.3, 500, 1.4, 1.8, 11.0)
		rubble(b, 0.2, 8, 0.16))
	# A mech bumping into things. Three things to bump into: "metal" is a container (a big hollow steel box: it booms
	# and rings on), "plate" is the wall and the steel crates (thick, solid: a short hard clank), "stone" is a
	# barrier (a dull thud and grit, no ring). And three ways: a bash at speed, a tap, and a scrape along it.
	make("bash_metal", 1.0, func(b: Buf):
		noise(b, 0.0, 0.04, 7000, 2000, 0.8, 60.0)            # the crack of the first touch
		tone(b, 0.0, 0.7, 70, 34, 1.1, 6.0)                   # the box booms
		metal(b, 0.0, 0.95, 62, 0.8, 5.0)                     # and its walls ring on
		metal(b, 0.01, 0.5, 190, 0.3, 10.0)
		band(b, 0.0, 0.3, 380, 1.3, 1.5, 12.0))
	make("tap_metal", 0.4, func(b: Buf):
		noise(b, 0.0, 0.02, 4000, 1500, 0.4, 120.0)
		tone(b, 0.0, 0.16, 110, 60, 0.6, 22.0)
		metal(b, 0.0, 0.36, 120, 0.5, 13.0, 6, 0.8))
	make("scrape_metal", 0.5, func(b: Buf):
		band(b, 0.0, 0.5, 900, 2.0, 1.2, 5.0)                 # steel dragging on steel
		band(b, 0.0, 0.5, 2300, 3.0, 0.6, 6.0)
		noise(b, 0.0, 0.5, 3000, 1200, 0.5, 4.0, 600.0)
		metal(b, 0.0, 0.45, 410, 0.15, 6.0, 5, 1.0)           # the box hums with it
		tone(b, 0.0, 0.4, 80, 60, 0.3, 6.0))
	make("bash_plate", 0.7, func(b: Buf):
		noise(b, 0.0, 0.03, 8000, 2500, 0.8, 70.0)
		tone(b, 0.0, 0.4, 95, 45, 1.1, 9.0)
		metal(b, 0.0, 0.5, 150, 0.7, 9.0, 7, 0.6)
		band(b, 0.0, 0.2, 480, 1.3, 1.4, 14.0))
	make("tap_plate", 0.3, func(b: Buf):
		noise(b, 0.0, 0.015, 5000, 2000, 0.4, 140.0)
		tone(b, 0.0, 0.1, 160, 80, 0.5, 30.0)
		metal(b, 0.0, 0.26, 210, 0.5, 18.0, 5, 0.9))
	make("scrape_plate", 0.5, func(b: Buf):
		band(b, 0.0, 0.5, 1300, 2.5, 1.1, 5.0)
		noise(b, 0.0, 0.5, 4000, 1500, 0.45, 4.5, 900.0)
		metal(b, 0.0, 0.45, 520, 0.12, 7.0, 5, 1.0))
	make("bash_stone", 0.6, func(b: Buf):
		tone(b, 0.0, 0.4, 85, 38, 1.2, 10.0)                  # a dead thud: stone doesn't ring
		noise(b, 0.0, 0.3, 1600, 300, 1.4, 14.0)
		band(b, 0.0, 0.2, 600, 1.2, 1.0, 18.0)
		rubble(b, 0.08, 8, 0.2))                              # grit knocked loose
	make("tap_stone", 0.25, func(b: Buf):
		tone(b, 0.0, 0.12, 120, 60, 0.6, 30.0)
		noise(b, 0.0, 0.1, 1400, 400, 0.9, 36.0))
	make("scrape_stone", 0.5, func(b: Buf):
		noise(b, 0.0, 0.5, 1800, 500, 1.2, 5.0)               # grinding
		band(b, 0.0, 0.45, 700, 1.5, 0.8, 6.0)
		rubble(b, 0.05, 6, 0.12))
	# reloading: a heavy catch lets go, the magazine drags out, a breath of air
	make("reload", 0.8, func(b: Buf):
		tone(b, 0.0, 0.1, 170, 70, 0.9, 28.0)
		metal(b, 0.0, 0.2, 230, 0.4, 22.0, 6, 0.9)
		band(b, 0.1, 0.4, 420, 1.3, 0.9, 7.0)
		noise(b, 0.08, 0.5, 5000, 1800, 0.35, 8.0, 900.0)
		tone(b, 0.5, 0.14, 120, 55, 0.8, 24.0)
		metal(b, 0.5, 0.2, 160, 0.35, 22.0, 6, 1.0))
	# loaded: the full magazine slams home and the bolt locks, so you know it is ready without looking
	make("loaded", 0.45, func(b: Buf):
		tone(b, 0.0, 0.16, 190, 55, 1.2, 20.0)
		noise(b, 0.0, 0.03, 8000, 3000, 0.7, 80.0)
		metal(b, 0.0, 0.25, 210, 0.5, 18.0, 7, 0.8)
		tone(b, 0.13, 0.1, 260, 110, 0.7, 34.0)
		metal(b, 0.13, 0.25, 340, 0.35, 20.0, 6, 0.8))
	# pulling the trigger on an empty gun: a dull, dead knock
	make("empty", 0.16, func(b: Buf):
		tone(b, 0.0, 0.08, 210, 100, 0.8, 42.0)
		metal(b, 0.0, 0.1, 300, 0.3, 40.0, 5, 1.0)
		noise(b, 0.0, 0.02, 4000, 1500, 0.5, 110.0))
	# knocked out: a blast, the frame groans, then it crashes to the floor
	make("knock_out", 2.2, func(b: Buf):
		noise(b, 0.0, 0.04, 10000, 3000, 1.0, 60.0)
		tone(b, 0.0, 1.0, 90, 28, 1.3, 4.0)
		noise(b, 0.0, 1.0, 3000, 150, 1.4, 4.5)
		metal(b, 0.15, 0.9, 60, 0.8, 3.5)
		band(b, 0.0, 0.6, 400, 1.2, 2.0, 6.0)
		tone(b, 0.6, 0.8, 75, 30, 1.1, 5.5)
		metal(b, 0.6, 1.2, 120, 0.9, 4.5)
		noise(b, 0.6, 0.5, 2500, 300, 1.2, 8.0)
		rubble(b, 0.85, 14, 0.16))
	# a teammate is restarted: a turbine winds up from nothing, then the joints lock and it stands
	make("reboot", 1.5, func(b: Buf):
		tone(b, 0.0, 0.9, 32, 120, 1.0, 1.2)
		noise(b, 0.0, 0.9, 300, 2600, 0.8, 1.0)
		metal(b, 0.75, 0.5, 130, 0.7, 9.0)
		tone(b, 0.75, 0.35, 120, 45, 1.2, 10.0)
		noise(b, 0.78, 0.4, 5000, 1200, 0.7, 10.0, 700.0))
	# the countdown: a heavy lock dropping into place, then the arena horn
	make("count", 0.25, func(b: Buf):
		tone(b, 0.0, 0.12, 120, 60, 0.9, 28.0)
		metal(b, 0.0, 0.2, 420, 0.35, 22.0)
		noise(b, 0.0, 0.03, 5000, 2000, 0.6, 80.0))
	make("go", 0.9, func(b: Buf):
		tone(b, 0.0, 0.2, 110, 45, 0.8, 16.0)
		horn(b, 0.0, 0.8, 110, 0.9)
		horn(b, 0.0, 0.8, 165, 0.45))
	make("round_won", 1.4, func(b: Buf):
		tone(b, 0.0, 0.3, 100, 40, 0.9, 12.0)
		horn(b, 0.0, 0.45, 110, 0.8)
		horn(b, 0.42, 0.95, 146.8, 0.9)
		horn(b, 0.42, 0.95, 220, 0.35))
	make("draw", 0.9, func(b: Buf):
		horn(b, 0.0, 0.35, 98, 0.8)
		horn(b, 0.4, 0.5, 87.3, 0.8))
	# a menu button: a small switch
	make("click", 0.07, func(b: Buf):
		noise(b, 0.0, 0.02, 4000, 1500, 0.7, 120.0)
		tone(b, 0.0, 0.05, 180, 110, 0.5, 60.0))
	quit()


func make(title: String, seconds: float, recipe: Callable) -> void:
	_r.seed = hash(title)
	var made := Buf.new()
	made.d.resize(int(seconds * RATE))
	recipe.call(made)
	var b := made.d
	var peak := 0.001
	for i in b.size():
		b[i] = tanh(b[i] * 1.3)          # a little squash makes it hit harder
		peak = maxf(peak, absf(b[i]))
	var out := PackedByteArray()
	out.resize(b.size() * 2)
	var fade := int(0.01 * RATE)
	for i in b.size():
		var tail := minf(float(b.size() - 1 - i) / fade, 1.0)
		out.encode_s16(i * 2, int(b[i] / peak * 0.85 * tail * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = out
	w.save_to_wav("res://audio/%s.wav" % title)
	print("%-10s %.2f s" % [title, seconds])


## Holds the sound while a recipe adds to it (a packed array on its own would be copied).
class Buf:
	var d := PackedFloat32Array()


## A low sine that drops and dies away: the weight under an impact (decay: bigger = shorter).
func tone(b: Buf, at: float, dur: float, f0: float, f1: float, vol: float, decay: float) -> void:
	var phase := 0.0
	var start := int(at * RATE)
	for i in int(dur * RATE):
		if start + i >= b.d.size():
			return
		var t := float(i) / RATE
		phase += TAU * f0 * pow(f1 / f0, t / dur) / RATE
		b.d[start + i] += sin(phase) * vol * exp(-decay * t) * minf(t / 0.002, 1.0)


## Noise through a low-pass filter that slides from f0 to f1. cut: also remove everything below this.
func noise(b: Buf, at: float, dur: float, f0: float, f1: float, vol: float, decay: float, cut := 0.0) -> void:
	var a := 0.0
	var c := 0.0
	var low := 0.0
	var kc := 1.0 - exp(-TAU * cut / RATE)
	var start := int(at * RATE)
	for i in int(dur * RATE):
		if start + i >= b.d.size():
			return
		var t := float(i) / RATE
		var k := 1.0 - exp(-TAU * f0 * pow(f1 / f0, t / dur) / RATE)
		a += (_r.randf_range(-1, 1) - a) * k
		c += (a - c) * k
		low += (c - low) * kc
		b.d[start + i] += (c - low) * 2.2 * vol * exp(-decay * t) * minf(t / 0.001, 1.0)


## Noise squeezed round one pitch (sharp: bigger = more of a ring): grit, scrapes, a gun's bark.
func band(b: Buf, at: float, dur: float, f: float, sharp: float, vol: float, decay: float) -> void:
	var lo := 0.0
	var mid := 0.0
	var k := 2.0 * sin(PI * f / RATE)
	var start := int(at * RATE)
	for i in int(dur * RATE):
		if start + i >= b.d.size():
			return
		var t := float(i) / RATE
		lo += k * mid
		mid += k * (_r.randf_range(-1, 1) - lo - mid / sharp)
		b.d[start + i] += mid * vol * exp(-decay * t) * minf(t / 0.001, 1.0)


## Struck metal: many notes that don't agree with each other, the high ones dying first.
## dull: bigger = the high notes die sooner (a thick plate rather than a thin sheet).
func metal(b: Buf, at: float, dur: float, base: float, vol: float, decay: float, parts := 9, dull := 0.35) -> void:
	var start := int(at * RATE)
	var ratio := 1.0
	for p in parts:
		var f := base * ratio
		ratio *= _r.randf_range(1.22, 1.58)
		if f > 15000.0:
			break
		var own := decay * (0.7 + dull * p)
		var gain := vol / (1.0 + 0.45 * p)
		var phase := _r.randf() * TAU
		var step := TAU * f / RATE
		for i in int(dur * RATE):
			if start + i >= b.d.size():
				break
			var t := float(i) / RATE
			b.d[start + i] += sin(phase + step * i) * gain * exp(-own * t) * minf(t / 0.0008, 1.0)


## Bits of rubble pattering down after a crash.
func rubble(b: Buf, at: float, count: int, vol: float) -> void:
	for i in count:
		var t := at + i * 0.06 + _r.randf() * 0.04
		noise(b, t, 0.05, 2200, 800, vol * (1.0 - float(i) / (count + 1)), 50.0)


## A big air horn: two slightly different notes, rich and rough, that swell in and stop.
func horn(b: Buf, at: float, dur: float, f: float, vol: float) -> void:
	var start := int(at * RATE)
	for voice in [0.994, 1.006]:
		for n in range(1, 15):
			var fn: float = f * voice * n
			var gain := vol * 0.5 / n / (1.0 + pow(fn / 1100.0, 2.0))
			var phase := _r.randf() * TAU
			for i in int(dur * RATE):
				if start + i >= b.d.size():
					break
				var t := float(i) / RATE
				var env := minf(t / 0.04, 1.0) * minf((dur - t) / 0.12, 1.0)
				b.d[start + i] += sin(phase + TAU * fn * t) * gain * env
	noise(b, at, dur, 1800, 1200, vol * 0.08, 1.0, 400.0)
