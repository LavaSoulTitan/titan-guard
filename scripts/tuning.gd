class_name Tuning
## Every number that decides how the game feels, in one place.
## ALL OF THESE ARE GUESSES until a person has played it. Distances are metres.

# Moving
const WALK_SPEED := 9.0
const ACCEL := 45.0            # how fast a mech gets up to speed and stops
const AIR_CONTROL := 0.4       # how much of that it keeps while in the air

# Jumping: tons of metal, so a hard shove up, a fast drop and a heavy landing. No floating.
const JUMP_CROUCH := 0.07      # seconds the legs bend before the push
const JUMP_SPEED := 17.0       # gives a jump about 3.2 m high (a barrier is 2 m)
const GRAVITY_UP := 45.0
const GRAVITY_DOWN := 80.0     # it comes down faster than it went up
const LAND_HARD := 22.0        # hitting the floor at this speed is a full-strength landing
const LAND_TIME := 0.28        # how long the legs take to straighten after landing
const LAND_SLOW := 0.35        # walking speed just after a full-strength landing (1 = not slowed)
const CAM_LAG := 0.07          # the camera follows a jump this much later, so the mech leaps up the screen
const CAM_DIP := 0.7           # metres the camera drops on a full-strength landing

# Looking
const STICK_DEADZONE := 0.18
const STICK_CURVE := 1.7       # above 1: small pushes turn slowly, big ones fast
const TURN_SPEED := Vector2(150.0, 85.0)   # degrees a second at full stick (sideways, up/down)
const MOUSE_SPEED := 0.12      # degrees for each pixel of mouse movement
const PITCH_DOWN := -40.0
const PITCH_UP := 15.0
const PITCH_START := -9.0

# Aim help (controllers only). Light on purpose: a side-step must still dodge a shot.
const HELP_CONE := 2.5         # degrees from the crosshair to the other mech
const HELP_PULL := 0.6         # 0 = no help, 1 = every shot goes at the mech
const HELP_SLOW := 0.6         # the crosshair turns this much slower over a mech
# Not aim help: within this many degrees of a mech, the shot crosses the crosshair at that mech's distance.
const MEET_CONE := 20.0

# Cameras: where the camera sits behind the mech. x = to the right, y = up, z = back.
const CAM_PIVOT := 3.0         # the point on the mech the camera swings round (height)
const CAM_SPLIT := {"offset": Vector3(3.4, 2.0, 11.5), "fov": 56.0}   # concept A, side by side
const CAM_SOLO := {"offset": Vector3(4.6, 2.7, 14.8), "fov": 48.0}    # concept C, one player
const CAM_GUN := {"offset": GUN_PIVOT - Vector3(0, CAM_PIVOT, 0), "fov": 56.0}    # a computer mech looks along its gun

# Blaster
const GUN_PIVOT := Vector3(1.33, 5.0, 0.95)   # on top of the right shoulder: x = right, y = up, z = back
const SHOT_SPEED := 60.0
const SHOT_DAMAGE := 8.0
const SHOT_GAP := 0.2          # seconds between shots
const SHOT_LIFE := 2.0
const HEAT_PER_SHOT := 6.0     # out of 100
const COOL_DELAY := 0.35       # stop firing this long before the gun cools
const COOL_RATE := 45.0        # heat lost a second
const OVERHEAT_TIME := 2.0     # an overheated gun can't fire for this long

# Being hit. Longer than SHOT_GAP on purpose: rapid flashing is unsafe for some people's eyes.
const HIT_GLOW := 0.5

# Match
const HEALTH := 200.0
const WINS_NEEDED := 2         # best of 3
const ROUND_TIME := 90.0
const COUNTDOWN := 3.0
const ROUND_END_TIME := 3.5
const TARGET_RESPAWN := 3.0    # practice targets come back after this long

# Computer opponents (1 player). Every one of these is a guess.
#   turn: how fast it turns, as a part of a player's full stick     react: seconds from seeing you to firing
#   miss: how far its aim wanders, degrees                          lead: how well it aims ahead of a moving mech (0 to 1)
#   burst / rest: seconds it fires, then pauses                     heat_stop: it stops firing at this gun heat
#   hides: it goes behind cover when hurt or hot                    speed: part of full walking speed
#   shooters: how many opponents fire at the same time; the others wait their turn
const SKILLS := [
	{"name": "EASY", "turn": 0.5, "react": 0.7, "miss": 3.0, "lead": 0.3, "burst": 0.8, "rest": 1.4,
		"heat_stop": 999.0, "hides": false, "speed": 0.7, "shooters": 1},
	{"name": "NORMAL", "turn": 0.75, "react": 0.4, "miss": 1.6, "lead": 0.7, "burst": 1.4, "rest": 0.9,
		"heat_stop": 85.0, "hides": true, "speed": 0.85, "shooters": 1},
	{"name": "HARD", "turn": 1.0, "react": 0.2, "miss": 0.8, "lead": 1.0, "burst": 2.2, "rest": 0.5,
		"heat_stop": 80.0, "hides": true, "speed": 1.0, "shooters": 2},
]
const AI_HEALTH := [200.0, 130.0, 100.0]   # each opponent's health when there are 1, 2 or 3 of them
# Tactics: each opponent is dealt a different one at random every round, and changes to
# another now and then, so they don't all do the same thing.
#   range: how far from the player it likes to fight      flank: degrees round the player from the other opponents
#   step: how fast it side-steps (part of its speed)       swap: seconds before it side-steps the other way (shortest, longest)
const TACTICS := [
	{"name": "skirmish", "range": 18.0, "flank": 0.0, "step": 1.0, "swap": [1.0, 2.8]},
	{"name": "rush", "range": 11.0, "flank": 0.0, "step": 1.0, "swap": [0.6, 1.5]},
	{"name": "flank left", "range": 16.0, "flank": -90.0, "step": 0.8, "swap": [1.0, 2.5]},
	{"name": "flank right", "range": 16.0, "flank": 90.0, "step": 0.8, "swap": [1.0, 2.5]},
	{"name": "hang back", "range": 30.0, "flank": 0.0, "step": 0.45, "swap": [2.0, 4.0]},
]
const AI_RETHINK := [12.0, 20.0]   # seconds before an opponent changes tactic (shortest, longest)
const AI_APART := 8.0          # opponents closer together than this move apart
const AI_SPREAD := 50.0        # and they side-step until they are this many degrees apart, seen from the player
const AI_TURN_TIME := 3.0      # seconds before another opponent gets the turn to shoot
const AI_HIDE_HURT := 0.3      # it hides after losing this part of its health
const AI_HIDE_TIME := 2.5      # seconds it stays behind cover
