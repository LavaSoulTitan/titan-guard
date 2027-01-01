# Titan Guard

A 3D mech-versus-mech game, designed by a child (the designer) and built by the parent with Claude's help. Godot 4.7.2
(standard build, GDScript, Forward+). Windows PC first, also a Fire tablet. Offline. Two players side by side in split screen,
against each other or as a team, or one player against the computer.

@AGENTS.md

## Read only what the task needs
| File | When |
|---|---|
| [docs/design-decisions.md](docs/design-decisions.md) | before changing how the game plays, looks or sounds: what was decided, why, and what to leave alone |
| [docs/architecture.md](docs/architecture.md) | before changing code: how the scripts fit together, and the traps |
| [docs/todo.md](docs/todo.md) | to see what is open, unplayed or next |
| [docs/tablet.md](docs/tablet.md) | for anything on the Fire tablet: speed, touch, building, installing |
| [docs/mech-brawler-pvp-reference.md](docs/mech-brawler-pvp-reference.md) | for ideas on mechs, weapons, arenas and rules: a snapshot of the older 2D game, not this game's rules |
| [README.md](README.md) | how to play: update it when controls, menus or rules change |

## Rules that are easy to break
- Shots go where they look like they go: one straight line in full 3D from the gun barrel. Only MAX aim assist may curve one.
- A dodge must always beat aim assist. A hit makes a mech flinch but never stuns or slows it; a blast may shove it.
- No rapid flashing: hit effects fade slowly (photosensitive safety).
- Every feel number lives in scripts/tuning.gd and is a guess until docs/design-decisions.md says it was played.
- Never use the shared `randf()`, `shuffle()` or `pick_random()` for game rules; use `Brain.rng` (why: docs/architecture.md).
- Tablet: never turn MSAA on with a 3D scale below 1. It leaks memory until Android closes the game.
- Generated files are never edited by hand: audio/*.wav (tools/make_audio.gd), models/tanker.glb (tools/make_tanker.py),
  art/ icons (tools/make_icon.gd).
- Forward is -Z, 1 unit is 1 metre, a mech is about 5 m tall, physics runs at 120 ticks a second.

## Tests
```
godot --headless --path . --import
godot --headless --path . --fixed-fps 60 --quit-after 60000 -s tests/run_tests.gd
godot --headless --path . --fixed-fps 60 --quit-after 60000 -s tests/run_team_tests.gd
godot --headless --path . --fixed-fps 60 --quit-after 60000 -s tests/run_menu_tests.gd
godot --headless --path . --fixed-fps 60 --quit-after 60000 -s tests/run_tablet_tests.gd
godot --headless --path . --fixed-fps 60 --quit-after 60000 -s tests/run_challenge_tests.gd
```

## Keeping these notes short
This file is loaded into every session, so it holds only what every task needs. Put a decision and its reason in
design-decisions.md, how code works in a comment beside it (architecture.md only for what spans files), and open work in todo.md.
Say each thing once, replace what is out of date instead of adding to it, and delete a todo when it is done.
