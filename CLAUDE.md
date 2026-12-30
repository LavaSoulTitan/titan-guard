# Titan Guard: project context

**Read [AGENTS.md](AGENTS.md) first** for the working practices.

A 3D mech-versus-mech game designed by a child (the designer) and built by the parent with
Claude's help. It grew out of the PvP mode of Mech Brawler, a separate 2D game that stays as it is
and is only a reference for mechs, weapons and rules.

## Decided (2026-12-28)
- Godot 4 (standard build, GDScript, Forward+), Windows PC first, offline.
- Two players on one PC, split screen SIDE BY SIDE (concept A).
- One player, full screen, camera further back with the whole mech in view (concept C), against
  computer opponents (1 PLAYER, built 2026-12-28, not playtested). PRACTICE has targets that don't shoot.
- First playtest (2026-12-28): turning, aiming and camera distance feel right, leave them. Aim is inverted up/down by
  default. Jumps must feel like massive metal: explosive take-off, hard landing, never floaty (they do now: leave them).
- Sound brief from the parent: NOT arcade-like. Sounds convey feel, energy and impact: thumps, struck metal, air and grit.
  No beeps, zaps or jingles. After listening (2026-12-28): good overall; footsteps must be deep, never tinny. The hit keeps a clear ring (a deeper, duller one was tried and undone).
- First arena (2026-12-29): the parent picked STEEL DECK, a cargo platform at sea, from four looks (the others were Volcanic,
  Crystal and Frost). Built on the test arena's cover layout. Playtested the same day: runs smoothly, floor and cover
  read well, the mech feels solid. Leave those.
- From the same playtest: one-paced, so sprint (LT) and a low, fast side dodge (LB left, RB right: the parent's pick) in short bursts; three opponents were too
  hard on every level; opponents must not all walk at the player (snipe, flank, hide when badly hurt); the hit sound's clear
  ring is wanted, as it tells you that you hit. All built 2026-12-29, not playtested yet.
- Tanker (2026-12-30): the designer's second mech, on two triangular tank tracks in place of legs, picked from three
  concepts (A) and named by the designer. Its rules are the Rustback's for now. Playtested the same day: the driving and the
  crouch feel good, leave them. Asked for then: the tracks tip down at the front and push off the floor for a jump, and a
  clearer track sound, which was "a little indistinct". Both built and played that evening: "All looks good".
- How mechs are made (the parent, 2026-12-30): modelled as solid parts with real joints in the 3D modelling tool, for the game
  first. Set a triangle limit before modelling. Printing work (pins, sockets, fit checks) waits until a mech is really
  going to be printed; there is no printer yet.
- Fire tablet too (the parent asked for a build, 2026-12-30), with touch controls: one player, or two with two controllers. Played on the tablet the same day.
- Aim assist (2026-12-30): the parent picked "slow down near a target" plus "gentle pull", and not bending shots. Each player has
  OFF, LIGHT or STRONG. LIGHT as the default and all its numbers are guesses, not playtested.
  Later that day the parent asked for a fourth, stronger level that also has forgiving shots: MAX (built, not playtested).
- Open: the licence and the final name.

## Lessons kept from Mech Brawler
- Shots go where they look like they go: one straight line in full 3D from the gun barrel.
- Aim assist stays weak enough that a dodge beats it. It moves the crosshair and never bends a shot, except on MAX. There are tests for it.
- A hit makes a mech flinch (flash, rumble) but never stuns or slows it.
- No rapid flashing: hit effects fade slowly (photosensitive safety).
- Cover that hides a player's own mech turns see-through, on that player's half only.
- Cover is mirrored so it is fair. Floors read as flat ground.
- Guns sit on the shoulder, never in the hands. The first controller switched on is player 1.
- Don't copy Mech Brawler's weapon damage: it was tuned for robots.
- Its mechs, specials, weapons, arenas and match rules are written up in
  [docs/mech-brawler-pvp-reference.md](docs/mech-brawler-pvp-reference.md): a snapshot to borrow from, not this game's rules.

## Code (scripts/)
- tuning.gd: every feel number in one place (speed, jump, aim, camera, gun, match). All guesses until playtested.
- main.gd: menu, split screen, rounds, pause, who has which controller, the clock.
- mech.gd: walking, jumping, aiming, ammo, health. `camera_transform()` is
  the one source of truth for the camera, so the crosshair and the shots always agree.
- Aim assist (mech._find_help, _pull; numbers in Tuning.AIM_HELPS): near a mech the crosshair turns slower and is drawn to it, only
  while the player moves or aims, never against the way they turn, never through cover, and it lets go at the mech's edge.
  On MAX, Shots._curve also turns a shot that would miss by under `catch` metres into the mech, only over the last CATCH_FROM metres,
  towards where the mech is now (a walking one must still be led), never round cover.
  Sticks and touch only: not the mouse, not the computer's mechs. It replaced a hidden help that bent near misses.
- The menu must fit in 1080 (tests check): choices for two players go side by side (main._pair).
- Sprint and dodge (mech._use_boost, _dodge): one store of energy, `boost`, numbers under "Boost" in tuning.gd. A sprint takes
  longer strides (MechModel.stride, RUN_DOWN) so the feet still never skid.
- Ammo (mech._shoot, "Blaster" in tuning.gd): the parent asked to try a magazine and a reload button in place of overheating (2026-12-30).
  The magazine's size follows from MAGAZINE_TIME and SHOT_GAP, reloads never run out. X on a controller, R, or RELOAD on the tablet.
  Claude's guesses: 2 s to reload, no reloading by itself when empty (it clicks, and the display says what to press), the barrel tips up so
  others can see it. Computer mechs reload when empty (Brain._reload); NORMAL and HARD go behind cover for it and top up out of sight (`top_up`).
  Damage measured before and after: EASY and NORMAL the same; HARD alone does about a fifth more, even with a longer rest between bursts.
- Crouch (mech._duck, B or C, tap on and off; the parent asked for a way to duck): 1.1 m lower, slower, a shorter hit shape. Aim at
  `mech.chest()`, not position + CHEST, or shots go over a crouched mech. Computer mechs don't crouch yet.
- mech_model.gd: what a mech looks like: the Rustback model (models/rustback.glb), its paint, the shoulder blaster and every
  movement of its legs and arms. The walk is worked out while playing, not recorded: `_step()` says where each foot is, `_reach()`
  bends the leg to get it there, so a foot on the floor never skids. Looks only, except `gun_at` (where the gun
  really is after leaning, bobbing and crouching), which mech.gd uses so shots start at the barrel you see.
  A sprint is its own movement, not a faster walk (the parent asked, 2026-12-29): RUN_* numbers, long strides with both feet
  off the floor, body leaning in. Players' paint is in Mech.KINDS; the computer's mechs are Rustbacks in their own paint (main.gd RIVALS).
  The model is toy size, faces +Z and has no textures; legs and arms turn about X only.
- Mech.KINDS (mech.gd): the mechs a player can pick, each a row: name, `radius` of the column that shots hit and cover stops,
  `chest` height others aim at, its two paints. `mech.kind` is the row; set it before the mech goes into the game. Same rules
  for every kind for now. The menu's top row (P1 / P2, main._next_mech) changes Settings.mech; if both players pick the same
  kind, player 2 gets its second paint (main._paint). The computer's mechs and the practice targets are Rustbacks (kind 0).
- tanker_model.gd (TankerModel extends MechModel): what Tanker looks like and how it moves. The body is models/tanker.glb; the
  treads are made in code, 46 links a track drawn as one MultiMesh. Each link is moved round its track by exactly how far the
  mech drove (`_belt`), so a link on the floor never slides, and the outer track runs further in a turn. mech.gd's leg
  direction is the way the tracks point. Crouching, the tracks slide apart (SPREAD) and the hull sits down between them (SIT).
  `gait()` and `step_sound` give it one clank ("track") every CLATTER metres in place of footsteps, so the clatter keeps time
  with its speed. Jumping (`_kick`, KICK, `_tip_for`): on the way up the tracks tip nose-down about their top wheels, by just
  as much as keeps their front wheels on the floor, up to KICK; on the way down they come level again. Not for a dodge.
  The beams that show in a crouch hang on their own holders (`_beams`), which slide with a track but never tip.
  On the tablet its pieces are joined like the Rustback's (Tablet.lighten, whose store is kept apart for each kind of mech by
  the model's script); wheels and tracks stay their own pieces so they still move. Played on the real tablet in 0.9: "stayed smooth" (not measured).
- A mech's parts outside its column: `MechModel.solids()` gives corner points and `solid_at()` where each is now; mech.gd
  makes them bodies on Arena.HIT_LAYER that only shots see (`Mech.ray` says the mech was hit), so a shot never flies
  through a track you can see. They don't stop walking: a crouched Tanker's tracks can poke into cover beside it.
- models/tanker.glb is made by `python3 tools/make_tanker.py <design>.json models/tanker.glb` (then `--import`) from the
  printable 3D design exported as .json (the design is not in the repository). It drops what can't be seen and thins the rest:
  35,000 triangles (the Rustback has 22,000), plus the treads. Never edit the .glb by hand. Models keep any gun a plain
  solid toy shape.
- settings.gd: remembered choices (the mech per player; inverted aim per player, default on; look sensitivity per player, a slider the parent asked
  for, 1.0 = the speeds in tuning.gd, never used by the computer's mechs; aim assist per player; sound volume) in user://settings.cfg; tests use another file.
- brain.gd: plays one mech for the computer. It only presses a player's buttons and turns no faster than a stick; its
  skill is one row of Tuning.SKILLS. Each is dealt a different tactic at random every round and changes it now and then
  (Tuning.TACTICS, Brain.deal; the parent asked for this after they all swarmed together), and they steer apart (AI_APART),
  side-step until they are spread round the player (AI_SPREAD) and come round different sides of the arena (Brain.lane).
  Most tactics have a post: a place it picks to fight from (Brain._pick_post) by distance, by where the player looks and
  away from the others' posts. Only a rusher walks at the player. Badly hurt (AI_LOW), most run and hide, then snipe.
  With 2 or 3 opponents each has less health and weaker shots (AI_HEALTH, AI_POWER).
  All its dice are Brain.rng: tests seed it, so a fight is the same every run. Never use the shared randf() for game
  rules: the sound uses it too, and how often depends on the real clock.
  Opponents take turns to shoot (Brain.share_turns). arena.gd has the walking grid
  (`grid`, `path()`, `hide_spots`) it uses to get round cover. A computer mech looks along its gun (Tuning.CAM_GUN).
  Mechs have a `team`; shots from the same team do nothing. The computer's mechs are repainted Rustbacks with the designer's
  mech names (main.RIVALS).
- dust.gd: dust thrown out by take-offs and landings.
- sound.gd: plays audio/*.wav, quieter the further it is from the nearest player; LEVELS sets the mix. The files are made by
  tools/make_audio.gd (run it, then `--import`); never edit them by hand.
- tablet.gd: all that differs on the tablet (`Tablet.on`): the Compatibility renderer (project.godot, only for mobile), the 3D drawn at
  part of the screen's sharpness (the PICTURE choice, PICTURES), painted-on shadows, cheap paint, each mech joined into about 13 meshes, an FPS
  counter by the clock. The PC is unchanged. NEVER turn MSAA on there: with a scale below 1 it leaks memory on Mali chips until the game is closed
  (version 0.1 did, after 2 minutes at 20 to 25 FPS; 0.2 stayed level at 41 FPS). The cover and wall are one mesh per player (join_arena); the
  shader leaves out see-through pieces. Sharpness and mechs cost nothing measurable, the arena did. speed_test.gd: SPEED TEST on the tablet's menu, half a minute, says what costs time.
  One player's 3D is drawn straight to the screen (PlayerView.whole; two players still need a picture each, copied to the screen afterwards):
  The speed sinks with time on this tablet (48 to 10 FPS in minutes, whatever is drawn; Mech Brawler's debug-notes.md has the same), as
  finished pictures wait ever longer for the screen. screen_watch.gd cures it by asking Android for new screen buffers when a match starts and when
  the speed has sunk. Shown to work in a test in 0.7 (24 to 47 FPS, steady for 3 minutes); in real play in 0.8 it held 43 to 50 FPS for 10 minutes, one opponent. Logs "SPEED now".
  Try it on a PC: `godot --path . --rendering-method gl_compatibility -- --tablet`.
- touch_controls.gd: the on-screen stick and buttons for player 1, read by player_input.gd like a controller. A connected controller
  replaces them. The health, boost and ammo bars move to the top while they show. Layout and TOUCH_SPEED are guesses.
- shots.gd: pooled bullets and sparks. player_input.gd: one player's buttons (`scripted` lets tests press them).
- player_view.gd: one player's camera and heads-up display.
- arena.gd: the STEEL DECK: where everything is and what stops a shot (PIECES: every piece gets a twin), and the see-through
  pictures (one set of layers per player). The wall stops shots up to 3.5 m; an unseen fence above it stops only mechs.
- deck.gd: what the Steel Deck looks like (surfaces, containers, wall, sea, cranes, ships, sky). Every piece of cover must fill
  its solid box and stay inside it, so shots stop where they seem to; there is a test for it.
- mesh_maker.gd: joins many boxes and tubes into one mesh with its own colours, so detail stays cheap to draw.
- Forward is -Z, 1 unit is 1 metre, a mech is about 5 m tall. Physics runs at 120 ticks a second.
- Window stretch is off on purpose: 3D is drawn at the screen's own size, and the display scales itself.

## Tests
`godot --headless --path . --import`, then
`godot --headless --path . --fixed-fps 60 --quit-after 60000 -s tests/run_tests.gd`

Tablet and touch: the same command with `-s tests/run_tablet_tests.gd`.

## Tablet build
`powershell -ExecutionPolicy Bypass -File tools\build_android.ps1` on the parent's PC makes ..\builds\TitanGuard.apk (add -Install for a
tablet on USB). First put version/code in export_presets.cfg up by one. The package is com.titanguard.game, no permissions.
Icons: tools/make_icon.gd. The cloud can export too, but only with a throwaway key, so never hand out that APK.

## Next
0. Tanker, still Claude's guesses: the same rules as the Rustback, a hit column 3.4 m wide, the paints. Then: should the
   computer use Tanker, and should mechs differ in speed or health? If a sound ever needs a real recording to be modelled
   on, the parent can pick free ones (only CC0 may go in this public repository).
   Also playtest the ammo and reload: the 2 seconds, the X button, and whether an empty gun should reload by itself.
1. The parent and the designer playtest 1 PLAYER; tune Tuning.SKILLS, AI_HEALTH, AI_POWER, the Boost numbers and the rest (all guesses).
2. For the parent to check when playing: leading a moving mech. A shot aimed beside a mech now crosses the crosshair at
   that mech's distance (Tuning.MEET_CONE, mech._aim); before, it crossed far behind and passed up to a metre to one side.
   The coordinator asked for this, not the parent.
3. Then more mechs, weapons and arenas one at a time.
