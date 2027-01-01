class_name ThreeDecks
extends Arena
## The first challenge arena (concept A, picked by the parent): a long cargo platform cut into three decks by walls of
## containers, with a gate in each wall. Flat for now: the walkway over deck 2 and the raised landing pad come later.
## The way through runs along +X. challenge.gd opens and shuts the gates and says which deck is being fought on.

const ENDS := [-100.0, -34.0, 28.0, 100.0]      # where each deck starts and the next begins
const GATE := Vector3(1.4, 7.4, 15.0)
const GATE_TIME := 1.6                          # seconds a gate takes to sink into the deck or come up
const PAD := Vector3(68, 0, 0)                  # the middle of the landing pad, where the boss comes down
const SHUT := Color("e0301c")
const OPEN := Color("2fd060")

const R := "b9472a"
const B := "2a6c9a"
const Y := "d3a02c"
const G := "4d8060"
const W := "8b949c"
## [what it is, where, size, colours from the bottom up]
const LAYOUT := [
	# deck 1: open, with low cover
	["barrier", Vector3(-74, 0, -13), Vector3(1.2, 2, 6), []], ["barrier", Vector3(-62, 0, 9), Vector3(1.2, 2, 6), []],
	["barrier", Vector3(-52, 0, -5), Vector3(1.2, 2, 6), []], ["barrier", Vector3(-50, 0, 21), Vector3(6, 2, 1.2), []],
	["barrier", Vector3(-78, 0, 17), Vector3(6, 2, 1.2), []], ["containers", Vector3(-66, 0, -27), Vector3(9, 3.7, 3.6), [G]],
	["containers", Vector3(-84, 0, 29), Vector3(9, 3.7, 3.6), [B]], ["crate", Vector3(-57, 0, -20), Vector3(2.4, 2.4, 2.4), []],
	["crate", Vector3(-44, 0, 11), Vector3(2.4, 2.4, 2.4), []], ["crate", Vector3(-46, 0, -25), Vector3(2.4, 2.4, 2.4), []],
	# deck 2: a maze of containers
	["containers", Vector3(-20, 0, -16), Vector3(9, 3.7, 3.6), [R]], ["containers", Vector3(-20, 0, 13), Vector3(3.6, 7.4, 9), [B, W]],
	["containers", Vector3(-4, 0, -2), Vector3(9, 3.7, 3.6), [Y]], ["containers", Vector3(12, 0, -17), Vector3(3.6, 7.4, 9), [G, R]],
	["containers", Vector3(13, 0, 15), Vector3(9, 3.7, 3.6), [R]], ["containers", Vector3(-4, 0, 25), Vector3(3.6, 3.7, 9), [W]],
	["containers", Vector3(-6, 0, -28), Vector3(9, 3.7, 3.6), [B]], ["crate", Vector3(3, 0, 11), Vector3(2.4, 2.4, 2.4), []],
	["crate", Vector3(-12, 0, -9), Vector3(2.4, 2.4, 2.4), []], ["barrier", Vector3(17, 0, 2), Vector3(1.2, 2, 6), []],
	# deck 3: the landing pad, with a little to hide behind round its edge
	["barrier", Vector3(56, 0, -14), Vector3(6, 2, 1.2), []], ["barrier", Vector3(56, 0, 14), Vector3(6, 2, 1.2), []],
	["containers", Vector3(46, 0, -27), Vector3(9, 3.7, 3.6), [W]], ["containers", Vector3(46, 0, 27), Vector3(9, 3.7, 3.6), [Y]],
	["containers", Vector3(88, 0, -24), Vector3(3.6, 3.7, 9), [R]], ["containers", Vector3(88, 0, 24), Vector3(3.6, 3.7, 9), [B]],
	["crate", Vector3(72, 0, -27), Vector3(2.4, 2.4, 2.4), []], ["crate", Vector3(72, 0, 27), Vector3(2.4, 2.4, 2.4), []],
]

var gates: Array = []              # each gate's body
var _lights: Array = []            # and the paint of its lamps
var _open := [0.0, 0.0]            # how far each has sunk, 0 shut to 1 open
var _to := [0.0, 0.0]
var _all_posts: Array = []
var _all_hides: Array = []


func _init() -> void:
	half = Vector2(100, 36)
	ring = Vector3(PAD.x, PAD.z, 15)
	ways_round = false


func _ready() -> void:
	super()
	_all_posts = posts
	_all_hides = hide_spots


func _furnish() -> void:
	for c in LAYOUT:
		_piece(c[0], c[1], c[2], c[3])
	var five := [R, W, B, Y, G]
	for g in 2:
		var x: float = ENDS[g + 1]
		for k in 6:
			var z: float = [-31.25, -21.75, -12.25, 12.25, 21.75, 31.25][k]
			_piece("containers", Vector3(x, 0, z), Vector3(3.6, 7.4, 9.5), [five[(k + g) % 5], five[(k + g + 2) % 5]])
		# a beam over the way through. Mechs walk under it, so it isn't in `cover`
		_block(Vector3(x, 8.2, 0), Vector3(2.4, 1.8, 19), Deck.cover("beam", Vector3(2.4, 1.8, 19), []))


func _moving_parts() -> void:
	for g in 2:
		var at := Vector3(ENDS[g + 1], 0, 0)
		var body := _block(at, GATE, Deck.cover("gate", GATE, []))
		gates.append(body)
		_gates[body] = {"at": at, "size": GATE}
		cover.append([at, GATE, "metal"])
		var lamp := StandardMaterial3D.new()
		lamp.emission_enabled = true
		_lights.append(lamp)
		for side in [-1.0, 1.0]:
			for strip in [[Vector3(0.1, 0.3, 12), Vector3(side * 1.22, 9.1, 0)], [Vector3(0.1, 1.0, 1.0), Vector3(side * 1.22, 9.1, 8.2)], [Vector3(0.1, 1.0, 1.0), Vector3(side * 1.22, 9.1, -8.2)]]:
				var n := MeshInstance3D.new()
				n.mesh = BoxMesh.new()
				n.mesh.size = strip[0]
				n.position = at + strip[1]
				n.material_override = lamp
				n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(n)
	_show_gates()


## Open or shut a gate. It takes GATE_TIME, and stops shots and mechs for as long as you can see it.
func set_gate(g: int, open: bool, now := false) -> void:
	_to[g] = 1.0 if open else 0.0
	if now:
		_open[g] = _to[g]
		_place_gate(g)
		_show_gates()


func gate_open(g: int) -> bool:
	return _open[g] >= 1.0


func _physics_process(delta: float) -> void:
	for g in 2:
		if _open[g] != _to[g]:
			_open[g] = move_toward(_open[g], _to[g], delta / GATE_TIME)
			_place_gate(g)
			_show_gates()


func _place_gate(g: int) -> void:
	var body: StaticBody3D = gates[g]
	body.position.y = GATE.y / 2.0 - smoothstep(0.0, 1.0, _open[g]) * (GATE.y + 0.1)
	if _open[g] >= 1.0 and not body in _gone:
		_gone.append(body)
		_set_piece(body, false)
	elif _open[g] < 1.0 and body in _gone:
		_gone.erase(body)
		_set_piece(body, true)


func _show_gates() -> void:
	for g in 2:
		var c := SHUT.lerp(OPEN, _open[g])
		_lights[g].albedo_color = c
		_lights[g].emission = c
		_lights[g].emission_energy_multiplier = 0.7


## Opponents only use the places on this deck.
func fight_on(deck: int) -> void:
	var here := func(p: Vector3): return p.x > ENDS[deck] + 3.0 and p.x < ENDS[deck + 1] - 3.0
	posts = _all_posts.filter(here)
	hide_spots = _all_hides.filter(here)


## Where player `i` of `people` starts on a deck.
func start_of(deck: int, i: int, people: int) -> Vector3:
	return Vector3(ENDS[deck] + 16.0, 0, (i - (people - 1) / 2.0) * 12.0)
