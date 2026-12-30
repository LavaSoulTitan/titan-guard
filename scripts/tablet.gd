class_name Tablet
extends RefCounted
## What is different on the Fire tablet: simpler light, a smaller 3D picture and touch controls.
## The rules, speeds and sizes of the game are the same as on the PC.
## To try the tablet version on a PC: godot --path . --rendering-method gl_compatibility -- --tablet

## The PICTURE choice: how much of the screen's own sharpness the 3D is drawn at, how smooth its
## edges are, and whether things cast shadows. Guesses until played on the tablet.
const PICTURES := [
	{"name": "FAST", "scale": 0.5, "msaa": Viewport.MSAA_DISABLED, "shadows": false},
	{"name": "MEDIUM", "scale": 0.6, "msaa": Viewport.MSAA_2X, "shadows": true},
	{"name": "SHARP", "scale": 0.85, "msaa": Viewport.MSAA_2X, "shadows": true},
]

static var on := OS.has_feature("mobile") or "--tablet" in OS.get_cmdline_user_args()


## One player's 3D view. Its health bars and crosshair stay at full sharpness.
static func set_view(v: SubViewport) -> void:
	if on:
		var p: Dictionary = PICTURES[Settings.picture]
		v.scaling_3d_scale = p.scale
		v.msaa_3d = p.msaa
		v.mesh_lod_threshold = 3.0          # simpler mechs in the distance


static func set_sun(sun: DirectionalLight3D) -> void:
	if on:
		sun.shadow_enabled = PICTURES[Settings.picture].shadows
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		sun.directional_shadow_max_distance = 80.0


static func set_sky(env: Environment) -> void:
	if on:
		env.ssao_enabled = false
		env.glow_enabled = false
