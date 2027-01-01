# Architecture

Each script opens with a comment saying what it does; this file covers what spans files and what surprises people.

## Map (scripts/)
| Script | Job |
|---|---|
| tuning.gd | every feel number |
| main.gd | matches, split screen, rounds, pause, clock, who has which controller |
| menu.gd, menu_stage.gd | every screen with buttons (home, garage, settings, controls, pause, end of a match); the mechs on the deck behind them |
| mech.gd | the rules of one mech: moving, boost, crouch, aiming, aim assist, ammo, health. `KINDS` lists the mechs to pick |
| mech_model.gd, tanker_model.gd | what a mech looks like and how it moves. TankerModel extends MechModel |
| shots.gd, dust.gd | pooled bullets, rockets, sparks and dust. shots.gd decides who a blast or a hammer blow hurts and shoves |
| blast.gd | what a blast and a broken crate look like; `Blasts.LEVELS` is the EFFECTS setting |
| blast_max.gd | EFFECTS MAX (PC only): rocket trails and blasts as soft smoke and fire, drawn by its own shaders |
| brain.gd | plays one mech for the computer, against one player or a team |
| challenge.gd, three_decks.gd | a challenge: waves, gates, losing and winning; its arena, which extends Arena |
| foe_brain.gd, foe_model.gd | a challenge's opponents: how they fight (extends Brain) and look (extends MechModel, built in code) |
| arena.gd, deck.gd, mesh_maker.gd | where cover is and what stops a shot; what it looks like; joining shapes into one mesh |
| player_input.gd, touch_controls.gd | one player's buttons (`scripted` lets tests press them); the tablet's on-screen ones |
| player_view.gd | one player's camera and display |
| settings.gd, sound.gd | remembered choices; sound effects, whose mix is `LEVELS` |
| tablet.gd, screen_watch.gd, speed_test.gd | tablet only, see [tablet.md](tablet.md) |

## Aiming and shots
- `Mech.camera_transform()` is the one source of truth for the camera, so the crosshair and the shots always agree.
- A mech's two sides are `sides` (rows of `Mech.PARTS`, left then right), with `loads`, `reloads` and `swings` for each.
  `ammo`, `rockets`, `swing`, `model.gun`, `pod` and `hammer` are the first side that has one, for the Brain and old tests.
- `MechModel.spots` is where each side's blaster or pod really is after leaning, bobbing and crouching. mech.gd uses it so that shots start at the
  barrel you see. It is the only thing in a model that affects the rules.
- `MechModel.pod_at` is the same for the rocket pod. `Shots.launch` looks from the mech to the pod to its front, so a pod
  poked into cover blows up there and never fires through it.
- Aim at `mech.chest()`, never position plus a fixed height, or shots go over a crouched mech.
- Aim assist (`Mech._find_help`, `_pull`) works only while the player moves or aims, never against the way they turn, never
  through cover, and lets go at the mech's edge. MAX also uses `Shots._curve`. Tests check that a dodge still beats it.

## Mechs and their models
- `mech.kind` is a row of `Mech.KINDS`; set it before the mech enters the game. If both players pick the same kind, player 2
  gets its second paint. The computer's mechs (`main.RIVALS`) and practice targets are repainted Rustbacks.
- The walk is worked out while playing, not recorded: each foot is told where to be and the leg follows, so a foot on the floor
  never skids. Tanker's treads work the same way: each link moves by exactly how far the mech drove. Both are tested.
- A challenge's opponents are a `Mech` with `foe` set: a row of `FoeModel.ROWS` takes the place of `KINDS`, so use `wide()`, `tall()` and
  `far()`, never the constants. Their blows are in `Tuning.FOE_BLOWS`; `model.blows` swaps in other numbers for one blow. They are all
  made before the fight and parked (not in the tree's physics, far below) between waves.
- An arena's size is `arena.half`, not `Arena.HALF`, which is only the first arena's.
- Parts outside a mech's hit column: `MechModel.solids()` and `solid_at()` describe them, and mech.gd makes bodies on
  `Arena.HIT_LAYER` that only shots see.
- A mech walks as one round column, but its shoulders, arms, gun, legs and tracks reach past it. `MechModel.measure()`
  boxes every piece each frame (`hull_print`, `footprints()`); `Mech._clear_body` and `Arena.push_out` shove the mech
  out of any cover a piece is in. Legs are left alone in the air, never turn into cover, and the Rustback shortens its
  steps beside cover (`Mech._leg_room`).
- Two mechs keep apart the same way, with two boxes each (`Mech.outline`: hull with arms and gun, legs or tracks),
  tested by `Arena.apart`. The mech whose boxes moved into the other is the one shoved back (`Mech._mech_push`), and
  where it can the shove is straight away from the other mech, so they glance off and slip past.
- Bumps are heard: `Mech._touch` plays a bash or a tap as it arrives and `_scrape` while it slides. `Arena.stuff_at`
  names what was hit (metal, plate or stone), and each has its own three sounds.
- `gait()` and `step_sound` decide what a mech sounds like as it moves; Tanker gives one clank per CLATTER metres.
- The Rustback model is toy size, faces +Z and has no textures; its legs and arms turn about X only.

## Making a mech model
1. Set a triangle limit (Rustback 22,000; Tanker 35,000 plus treads). Model it in the 3D modelling tool at 33.3 mm = 1 m.
2. Export the design as .json (not kept in the repository) and convert it:
   `python3 tools/make_tanker.py <design>.json models/tanker.glb`, then `--import`. Copy the script for a new mech: its piece
   names are set per mech. It makes one piece per joint.
3. To thin a model, drop faces that can never be seen, then simplify with a small absolute error. General automatic thinning
   ruined flat panels and drive wheels. Treads are cheaper made in code (one MultiMesh) than modelled.
4. Look at it in real game pictures: close-ups showed lumpy wheels that the numbers did not.

## Who is on which side
`main.people` is how many are playing: they come first in `main.mechs`, the computer's mechs or targets after them. `pid`
is whose settings, colour and camera a mech has, `team` its side, `foes` who it fights, `mates` its teammates (team mode
only). In team mode `Mech._restart` gets a mech that is down going again, and `Brain._pick_foe` shares out the opponents.

## Computer opponents
- A Brain only presses a player's buttons. Skill is a row of `Tuning.SKILLS`, tactics are `Tuning.TACTICS`.
- Most tactics fight from a post (`_pick_post`) chosen by distance, where the player looks, and the others' posts. Opponents also
  steer apart, take different lanes round the arena, and take turns to shoot (`share_turns`).
- `Arena.path()` and `hide_spots` get them round and behind cover. Only cover 3.5 m or taller counts for hiding.

## Arena
- arena.gd's `PIECES` gives every piece a twin. A piece of cover must fill its solid box and stay inside it, so shots stop where
  they seem to; there is a test.
- Crates break (`Arena.hurt`) and come back each round (`restore`). `_set_crate` takes away the body, both pictures, the
  tablet's shadow and the squares in all three walking grids. `cover` still lists a broken crate: use `standing()`.
- See-through cover needs a solid and a ghost picture of each piece, on layers that belong to one player's camera.

## Traps
- **Dice:** sound.gd uses the shared dice only when an audio voice is free, which depends on the real clock. Game rules that used
  them gave a different fight every run, and a check failed 7 times in 12. Use `Brain.rng`; tests seed it.
  blast.gd uses the shared dice on purpose: it only draws.
- **Checks that fail by chance:** run them several times side by side and compare the printed numbers, which must be identical.
  Then ask whether the behaviour itself is wrong: that time the opponents really did still bunch up.
- Headless Godot gives no MultiMesh data back, so tests read tread positions from `TankerModel.link_at()`.
- Every menu screen must fit in 1080 high, above the strip along the bottom. tests/run_menu_tests.gd checks each one.
- The menu's deck is an arena in a world of its own. Drop it before a match makes another (`Menu.close`), or there are two at once.
- Window stretch is off on purpose: 3D is drawn at the screen's own size and the display scales itself.
- Keep project.godot in the Godot editor's own format, or opening the project shows it as changed.
