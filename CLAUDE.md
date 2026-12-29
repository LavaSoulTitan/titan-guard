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
  No beeps, zaps or jingles. After listening (2026-12-28): good overall; metal rings must be deep and short, never tinny (hit ring and footsteps were redone for this).
- First arena (2026-12-29): the parent picked STEEL DECK, a cargo platform at sea, from four looks (the others were Volcanic,
  Crystal and Frost). Built on the test arena's cover layout. Not playtested yet.
- Open: the licence and the final name.

## Lessons kept from Mech Brawler
- Shots go where they look like they go: one straight line in full 3D from the gun barrel.
- Aim help stays light, so a side-step dodges a shot. There is a test for it.
- A hit makes a mech flinch (flash, rumble) but never stuns or slows it.
- No rapid flashing: hit effects fade slowly (photosensitive safety).
- Cover that hides a player's own mech turns see-through, on that player's half only.
- Cover is mirrored so it is fair. Floors read as flat ground.
- Guns sit on the shoulder, never in the hands. The first controller switched on is player 1.
- Don't copy Mech Brawler's weapon damage: it was tuned for robots.

## Code (scripts/)
- tuning.gd: every feel number in one place (speed, jump, aim, camera, gun, match). All guesses until playtested.
- main.gd: menu, split screen, rounds, pause, who has which controller, the clock.
- mech.gd: walking, jumping, aiming, gun heat, health. `camera_transform()` is
  the one source of truth for the camera, so the crosshair and the shots always agree.
- mech_model.gd: what a mech looks like: the Rustback model (models/rustback.glb), its paint, the shoulder blaster and every
  movement of its legs and arms. The walk is worked out while playing, not recorded: `_step()` says where each foot is, `_reach()`
  bends the leg to get it there, so a foot on the floor never skids. Looks only, except `sink` (how low the hull rides), which
  mech.gd uses so shots start at the barrel you see. Every mech is a Rustback in its own paint (main.gd PAINT, RIVALS) for now.
  The model is toy size, faces +Z and has no textures; legs and arms turn about X only.
- settings.gd: remembered choices (inverted aim per player, default on; sound volume) in user://settings.cfg; tests use another file.
- brain.gd: plays one mech for the computer. It only presses a player's buttons and turns no faster than a stick; its
  skill is one row of Tuning.SKILLS. Each is dealt a different tactic at random every round and changes it now and then
  (Tuning.TACTICS, Brain.deal; the parent asked for this after they all swarmed together), and they steer apart (AI_APART),
  side-step until they are spread round the player (AI_SPREAD) and come round different sides of the arena (Brain.lane).
  All its dice are Brain.rng: tests seed it, so a fight is the same every run. Never use the shared randf() for game
  rules: the sound uses it too, and how often depends on the real clock.
  Opponents take turns to shoot (Brain.share_turns). arena.gd has the walking grid
  (`grid`, `path()`, `hide_spots`) it uses to get round cover. A computer mech looks along its gun (Tuning.CAM_GUN).
  Mechs have a `team`; shots from the same team do nothing. The computer's mechs are repainted Rustbacks with the designer's
  mech names (main.RIVALS).
- dust.gd: dust thrown out by take-offs and landings.
- sound.gd: plays audio/*.wav, quieter the further it is from the nearest player; LEVELS sets the mix. The files are made by
  tools/make_audio.gd (run it, then `--import`); never edit them by hand.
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
`godot --headless --path . --fixed-fps 60 --quit-after 30000 -s tests/run_tests.gd`

## Next
1. The parent and the designer playtest 1 PLAYER; tune Tuning.SKILLS, AI_HEALTH and the rest (all guesses).
2. For the parent to check when playing: leading a moving mech. A shot aimed beside a mech now crosses the crosshair at
   that mech's distance (Tuning.MEET_CONE, mech._aim); before, it crossed far behind and passed up to a metre to one side.
   The coordinator asked for this, not the parent.
3. The parent playtests the Rustback and its walk; and the Steel Deck; then more mechs, weapons and arenas one at a time.
