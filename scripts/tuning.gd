class_name Tuning
## Every number that decides how the game feels, in one place.
## ALL OF THESE ARE GUESSES until a person has played it. Distances are metres.

# Moving
const WALK_SPEED := 9.0
const ACCEL := 45.0            # how fast a mech gets up to speed and stops
const AIR_CONTROL := 0.4       # how much of that it keeps while in the air

# Boost: one store of energy for sprinting and dodging, so both come in short bursts.
const BOOST_DELAY := 0.6       # seconds before it starts to fill again
const BOOST_FILL := 32.0       # filled a second (it holds 100)
const BOOST_TIRED := 25.0      # run it empty and it must fill to here before the next sprint
const SPRINT_SPEED := 16.0
const SPRINT_COST := 38.0      # used a second: a full store is about 2.6 seconds
const SPRINT_FOV := 5.0        # the picture widens this many degrees at a sprint
const DODGE_SPEED := 25.0      # a low, fast hop: about 9 m sideways, landing after a third of a second
const DODGE_HOP := 7.5         # gives a hop about 0.6 m high
const DODGE_COST := 40.0      # two in a row, then a rest
const DODGE_GAP := 0.25        # seconds after landing before the next one
const DODGE_STOP := 170.0      # how hard the feet brake at the end of a dodge

# Crouching: press once to go down, again to stand up. Jumping, sprinting and dodging stand it up too.
const DUCK := 1.1              # metres lower; behind a single container (3.7 m) only the top still shows
const DUCK_SPEED := 4.0        # walking speed while crouched
const DUCK_CAM := 0.6          # the camera goes down this far with it

# Cover and other mechs shove a mech whose parts reach past its round body, instead of letting them through.
const FEET_PUSH := 12.0        # metres a second, the slowest cover or another mech shoves out a mech whose parts are in it
const YIELD_WAIT := 0.2        # seconds a mech waits for one that moved into it to back out, before it moves itself

# Bumping into cover and the wall: heard, with a sound for what it is made of.
const TAP_SPEED := 1.5         # metres a second into it: slower than this makes no sound
const BASH_SPEED := 7.0        # faster than this is a bash, not a tap (walking is 9, crouched 4)
const SCRAPE_SPEED := 2.5      # sliding along it faster than this scrapes
const SCRAPE_EVERY := 2.0      # metres slid between two scrapes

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
const TOUCH_SPEED := 0.16      # degrees for each step of a finger; the screen is 1080 steps high
# The look sensitivity slider multiplies the three speeds above. 1 = exactly those speeds.
const LOOK_MIN := 0.1         # low, so a child on a controller can go slow (the parent asked)
const LOOK_MAX := 2.0
const LOOK_STEP := 0.1
const PITCH_DOWN := -40.0
const PITCH_UP := 15.0
const PITCH_START := -9.0

# Aim assist, each player's own choice (controllers and touch; never the mouse or the computer's mechs).
# It moves the crosshair. Shots go where the crosshair is, except on MAX, where near misses curve in.
#   cone: it works this many degrees around a mech, weaker towards the edge
#   slow: the crosshair turns this much slower on a mech (1 = no slower)
#   pull: how fast the crosshair is drawn to a mech, degrees a second. Keep it well below what a
#         dodging mech needs (about 50 at 28 m), so a dodge still gets away
#   catch: forgiving shots: one that would miss a mech by less than this many metres curves into it
const AIM_HELPS := [
	{"name": "OFF", "cone": 0.0, "slow": 1.0, "pull": 0.0, "catch": 0.0},
	{"name": "LIGHT", "cone": 4.0, "slow": 0.6, "pull": 8.0, "catch": 0.0},
	{"name": "STRONG", "cone": 7.0, "slow": 0.4, "pull": 20.0, "catch": 0.0},
	{"name": "MAX", "cone": 9.0, "slow": 0.35, "pull": 26.0, "catch": 1.5},
]
const CATCH_FROM := 15.0       # metres before the mech where a forgiving shot may start to curve
const CATCH_TURN := 60.0       # how sharply it curves, degrees a second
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
const MAGAZINE_TIME := 6.4     # seconds of firing without a stop before it is empty (the parent asked for 6 to 7)
const MAGAZINE := int(MAGAZINE_TIME / SHOT_GAP + 0.5)    # so a faster gun holds more shots; this one holds 32
const RELOAD_TIME := 2.0       # it can't fire for this long; every reload fills the magazine, and they never run out
const AMMO_LOW := 0.25         # the display warns when less than this part of the magazine is left

# Rocket launcher, in place of the left arm (left trigger). A rocket leaves slowly and speeds up as it flies, so it can
# be dodged, and it blows up on the first thing it touches. The blast hurts less further out, and cover stops it.
const ROCKET_START := 16.0     # metres a second as it leaves the pod
const ROCKET_PUSH := 38.0      # and this much faster every second
const ROCKET_TOP := 48.0       # its top speed, slower than a blaster shot (30 m takes about 0.9 s)
const ROCKET_LIFE := 4.0
const ROCKET_GAP := 1.1        # seconds between rockets
const ROCKET_PACK := 4         # rockets in the pod
const ROCKET_RELOAD := 3.0     # seconds to fill the pod; the reload button fills the blaster and the pod together
const ROCKET_DAMAGE := 30.0    # to a mech it hits, or one within BLAST_FULL of the blast
const BLAST_FULL := 2.0        # metres from the blast to a mech's side for full damage
const BLAST_REACH := 6.5       # no damage or shove from here outwards
const BLAST_SHOVE := 12.0      # how fast a mech at the middle of a blast is thrown back, metres a second
const BLAST_LIFT := 4.0         # and up: a small hop
const SHOVE_SLIDE := 0.4       # seconds its feet grip less, so it slides. It can still steer, jump, dodge and shoot.
const SHOVE_GRIP := 0.25       # part of its usual grip in that time
const CRATE_HEALTH := 60.0     # a crate breaks after this much: eight blaster shots
const BLAST_CRATES := 4.0      # a blast does this many times its damage to a crate: one rocket anywhere near smashes it
# A blast thumps each player's camera, harder the nearer it is. One dip that fades, never a rattle.
# The hammer fist, which either side can carry. All guesses until played.
const HAMMER_WINDUP := 0.35    # seconds the arm goes up before the swing: time to see it coming and dodge
const HAMMER_STRIKE := 0.12    # seconds from there to the blow
const HAMMER_REST := 0.45      # seconds after the blow before another swing can start
const HAMMER_LUNGE := 16.0     # metres a second the swing throws the mech forward (about 4 m), or a hammer never reaches anyone
const HAMMER_REACH := 4.6      # metres ahead of the mech's middle that the blow reaches
const HAMMER_WIDE := 1.6       # and to each side of where the mech points
const HAMMER_DAMAGE := 45.0
const HAMMER_SHOVE := 14.0     # how fast a mech it hits is thrown back, metres a second
const HAMMER_LIFT := 3.0       # and up
const HAMMER_CRATES := 2.0     # it does this many times its damage to a crate: one blow smashes it
# The plain fist: a quick jab that needs no loading. Light, short, and it barely moves the mech. All guesses.
const FIST_WINDUP := 0.14
const FIST_STRIKE := 0.08
const FIST_REST := 0.22
const FIST_LUNGE := 10.0       # about 1.5 m
const FIST_REACH := 2.4       # short: the arm itself is
const FIST_WIDE := 1.3
const FIST_DAMAGE := 18.0
const FIST_SHOVE := 5.0
const FIST_LIFT := 1.0
const FIST_CRATES := 1.0       # four jabs break a crate

## The numbers for a hammer (Mech.HAMMER) or a fist, by name.
static func melee(part: int) -> Dictionary:
	if FOE_BLOWS.has(part):
		return FOE_BLOWS[part]
	if part == 1:
		return {"windup": HAMMER_WINDUP, "strike": HAMMER_STRIKE, "rest": HAMMER_REST, "lunge": HAMMER_LUNGE, "reach": HAMMER_REACH,
			"wide": HAMMER_WIDE, "damage": HAMMER_DAMAGE, "shove": HAMMER_SHOVE, "lift": HAMMER_LIFT, "crates": HAMMER_CRATES, "loud": 1.0}
	return {"windup": FIST_WINDUP, "strike": FIST_STRIKE, "rest": FIST_REST, "lunge": FIST_LUNGE, "reach": FIST_REACH,
		"wide": FIST_WIDE, "damage": FIST_DAMAGE, "shove": FIST_SHOVE, "lift": FIST_LIFT, "crates": FIST_CRATES, "loud": 0.45}

# The blows of a challenge's opponents (Mech.CLAW, SLAM and BOOSTER). A long windup, so each can be seen and dodged.
const FOE_BLOWS := {
	10: {"windup": 0.5, "strike": 0.16, "rest": 0.5, "lunge": 9.0, "reach": 3.1, "wide": 1.1, "damage": 14.0, "shove": 4.0, "lift": 1.0, "crates": 1.0, "loud": 0.4},
	11: {"windup": 0.8, "strike": 0.2, "rest": 0.7, "lunge": 11.0, "reach": 3.9, "wide": 1.5, "damage": 30.0, "shove": 12.0, "lift": 3.0, "crates": 3.0, "loud": 0.9},
	12: {"windup": 1.0, "strike": 0.2, "rest": 0.9, "lunge": 14.0, "reach": 7.0, "wide": 2.2, "damage": 42.0, "shove": 18.0, "lift": 4.0, "crates": 9.0, "loud": 1.0},
}
## WRECKER-01's other use of its booster hammer: it lights the motors and rams across the deck, in a straight line.
const BOSS_RAM := {"windup": 1.2, "strike": 0.75, "rest": 1.3, "lunge": 30.0, "reach": 7.0, "wide": 2.4, "damage": 38.0, "shove": 20.0, "lift": 5.0, "crates": 9.0, "loud": 1.0, "ram": true}

const CAM_KICK := 0.55         # metres the camera drops at a blast right beside the mech
const CAM_KICK_FOV := 3.0      # degrees the picture widens with it
const CAM_KICK_TIME := 0.45    # seconds until it has faded
const CAM_KICK_FAR := 40.0     # no thump from a blast further away than this

# Being hit. Longer than SHOT_GAP on purpose: rapid flashing is unsafe for some people's eyes.
const HIT_GLOW := 0.5

# Match
const HEALTH := 200.0
const WINS_NEEDED := 2         # best of 3
const ROUND_TIME := 90.0
const COUNTDOWN := 3.0
const ROUND_END_TIME := 3.5
const TARGET_RESPAWN := 3.0    # practice targets come back after this long

# Team mode: a player who is knocked out shuts down where they fell, and their teammate can restart them.
const REBOOT_REACH := 6.5      # metres between the middles of the two mechs: right beside it
const REBOOT_TIME := 3.0       # seconds the teammate must stay there; the ring runs back down at the same speed without them
const REBOOT_HEALTH := 0.4     # part of full health it gets up with

# Computer opponents (1 player and team). Every one of these is a guess.
#   turn: how fast it turns, as a part of a player's full stick     react: seconds from seeing you to firing
#   miss: how far its aim wanders, degrees                          lead: how well it aims ahead of a moving mech (0 to 1)
#   burst / rest: seconds it fires, then pauses                     top_up: out of sight, it reloads with less than this part left
#   hides: it goes behind cover when hurt or empty                  speed: part of full walking speed
#   shooters: how many opponents fire at the same time; the others wait their turn
#   dodge: chance that it dodges after being hit (0 to 1)
#   rockets: chance that it fires a rocket as it starts a burst (0 to 1)
const SKILLS := [
	{"name": "EASY", "turn": 0.5, "react": 0.7, "miss": 3.0, "lead": 0.3, "burst": 0.8, "rest": 1.4,
		"top_up": 0.0, "hides": false, "speed": 0.7, "shooters": 1, "dodge": 0.0, "rockets": 0.2},
	{"name": "NORMAL", "turn": 0.75, "react": 0.4, "miss": 1.6, "lead": 0.7, "burst": 1.4, "rest": 0.9,
		"top_up": 0.3, "hides": true, "speed": 0.85, "shooters": 1, "dodge": 0.15, "rockets": 0.4},
	{"name": "HARD", "turn": 1.0, "react": 0.2, "miss": 0.8, "lead": 1.0, "burst": 2.2, "rest": 0.9,
		"top_up": 0.6, "hides": true, "speed": 1.0, "shooters": 2, "dodge": 0.4, "rockets": 0.7},
]
const AI_HEALTH := [200.0, 110.0, 70.0]    # each opponent's health when there are 1, 2 or 3 of them
const AI_POWER := [1.0, 0.7, 0.45]        # and how hard its shots hit, as a part of a player's
# Against a team of two there are twice as many guns, but each opponent can still only shoot at one player. `shooters`
# above counts for each player, so two fire at once on EASY and NORMAL.
const TEAM_AI_HEALTH := [360.0, 200.0, 140.0]
const TEAM_AI_POWER := [1.3, 0.85, 0.7]
const AI_TARGET_TIME := 4.0    # seconds an opponent stays on one player before it thinks about the other
const AI_TARGET_SHARE := 30.0  # each other opponent already on a player makes that player seem this many metres further off
# Tactics: each opponent is dealt a different one at random every round, and changes to
# another now and then, so they don't all do the same thing.
#   range: how far from the player it likes to fight
#   post: it picks a place to fight from and stays round it, instead of circling the player
#   behind: how much it wants that place to be where the player isn't looking (0 = not at all)
#   step: how fast it side-steps (part of its speed)       swap: seconds before it side-steps the other way (shortest, longest)
const TACTICS := [
	{"name": "skirmish", "range": 20.0, "post": false, "behind": 0.0, "step": 1.0, "swap": [1.0, 2.8]},
	{"name": "rush", "range": 12.0, "post": false, "behind": 0.0, "step": 1.0, "swap": [0.6, 1.5]},
	{"name": "flank", "range": 22.0, "post": true, "behind": 16.0, "step": 0.7, "swap": [0.8, 2.0]},
	{"name": "snipe", "range": 44.0, "post": true, "behind": 0.0, "step": 0.35, "swap": [1.5, 3.0]},
	{"name": "guard", "range": 32.0, "post": true, "behind": 4.0, "step": 0.5, "swap": [1.0, 2.5]},
]
const AI_POST_TIME := [6.0, 11.0]  # seconds it fights from one place before finding another (shortest, longest)
const AI_POST_BAND := 9.0      # it also moves if the player gets this much nearer or further than it likes
const AI_LOW := 0.4            # with less than this part of its health left, it may run and hide
const AI_BRAVE := 0.25         # chance that it is one that fights on instead
const AI_RUN_TIME := 6.0       # seconds a badly hurt one stays hidden before it tries again, from far away
const AI_RETHINK := [12.0, 20.0]   # seconds before an opponent changes tactic (shortest, longest)
const AI_APART := 8.0          # opponents closer together than this move apart
const AI_SPREAD := 50.0        # and they side-step until they are this many degrees apart, seen from the player
const AI_TURN_TIME := 3.0      # seconds before another opponent gets the turn to shoot
const AI_HIDE_HURT := 0.3      # it hides after losing this part of its health
const AI_ROCKET_NEAR := 9.0  # it fires no rockets at a player closer than this
const AI_HIDE_TIME := 2.5      # seconds it stays behind cover

# Challenges: opponents to fight through to a boss (challenge.gd, foe_brain.gd). Every one of these is a guess.
#   health, pace (part of a player's walking speed), power (how hard its shots, rockets and blows hit)     team: health with two players
#   near: metres at which it strikes     rest: seconds between attacks (shortest, longest)     charge: seconds it glows before it fires
#   turn, miss, lead, speed, dodge, top_up: as in SKILLS     ram: furthest the boss rams from     volley: seconds of rockets
const FOES := {
	"SCRAPPER": {"health": 32.0, "pace": 0.95, "power": 1.0, "near": 5.4, "rest": [0.8, 1.6], "turn": 1.0, "miss": 0.0, "lead": 0.0, "speed": 1.0, "dodge": 0.0, "top_up": 0.0},
	"GUNNER": {"health": 48.0, "pace": 0.6, "power": 1.8, "near": 0.0, "rest": [1.3, 2.1], "charge": 1.0, "turn": 0.5, "miss": 1.4, "lead": 0.3, "speed": 1.0, "dodge": 0.0, "top_up": 0.5},
	"BRUISER": {"health": 140.0, "pace": 0.65, "power": 1.0, "near": 6.2, "rest": [1.0, 1.8], "turn": 0.7, "miss": 0.0, "lead": 0.0, "speed": 1.0, "dodge": 0.0, "top_up": 0.0},
	"WRECKER-01": {"health": 900.0, "team": 1.6, "pace": 0.65, "power": 0.9, "near": 10.5, "rest": [1.3, 2.1], "charge": 1.0, "volley": 2.4, "ram": 30.0, "turn": 0.7, "miss": 1.5, "lead": 0.3, "speed": 1.0, "dodge": 0.0, "top_up": 0.0},
}
const BOSS_ANGER := {"rest": 0.6, "pace": 1.3, "windup": 0.85}    # below half its health: shorter rests, faster, less warning
const FOE_POST := {"name": "gun", "range": 26.0, "post": true, "behind": 0.0, "step": 0.5, "swap": [1.5, 3.0]}    # how a Gunner picks its place, as in TACTICS
const FOE_TURNS := 2           # how many attack at the same time, for each player; the others circle
const FOE_WAIT_AT := 11.0      # metres from the player while they do
const FOE_DROP := 32.0         # metres up in the air where they start to fall
const FOE_WAVE_GAP := 1.5      # seconds between two waves
const FOE_LIES := 2.5          # seconds a beaten one stays on the deck
const DECK_REPAIR := 0.5       # part of full health each player gets back when a deck is cleared
