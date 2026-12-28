# Working practices for agents (and people)

Read [CLAUDE.md](CLAUDE.md) too: it holds the design and the code layout.

## Git
- Never commit straight to `main`. Work on a short-lived branch, open a pull request, squash merge.
- Branch names are lower case with hyphens.
- NEVER merge until the parent writes "merge" or "go ahead" in that thread. A thumbs-up or
  "looks good" is not a merge word; ask. Say plainly when something is unmerged or not playtested.

## Privacy (the repository is public)
- No passwords, keys, keystores, email addresses or personal names, also not in folder paths.
  Refer to people as the parent, the designer and the player.

## The game is for a child
- No ads, purchases, accounts or online features. No gore.
- Original mechs, names, art, sound and levels only. Never recreate an existing game.

## How work is done
- Show concept pictures first and build only the one the parent picks.
- Keep every step small enough to play. Explain steps plainly, click by click.
- An agent cannot judge game feel. Ask the parent to playtest and treat untested numbers as guesses.
- When saves exist: never wipe one easily, and tests must never read or write real saves.
- Godot 4.7.2, standard build, GDScript. Latest fully patched LTS of any SDK or JDK.
- Run the tests before every pull request (command in CLAUDE.md).
