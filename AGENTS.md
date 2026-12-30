# Working practices

## Git
- Never commit straight to `main`. Work on a short-lived branch (lower case, hyphens), open a pull request, squash merge.
- NEVER merge until the parent writes "merge" or "go ahead" in that thread. A thumbs-up or "looks good" is not a merge word;
  ask. Say plainly when something is unmerged, not playtested or not on a device.
- Pull requests stacked on each other conflict after a squash merge. After each one lands, check that main's files equal the
  branch it came from, merge main into the next branch with `-s ours`, then point that pull request at main.

## Privacy (the repository is public)
- No passwords, keys, keystores, email addresses or personal names, also not in folder paths.
  Refer to people as the parent, the designer and the player.

## The game is for a child
- No ads, purchases, accounts or online features. No gore.
- Original mechs, names, art, sound and levels only. Never recreate an existing game or character.
- Mech Brawler, the older 2D game, is a read-only reference. Never change its repository from here.

## How work is done
- Show concept pictures first and build only the one the parent picks, by letter. Keep every step small enough to play.
- Explain steps plainly, click by click. The parent wants suggestions challenged when there is a better way.
- An agent cannot judge feel, hear sounds or predict tablet speed. Ask for a playtest and treat untested numbers as guesses.
- Tests never read or write real settings or saves. Never make a save easy to wipe.
- Run the tests before every pull request that changes the game (not for notes alone). Use the latest fully patched LTS of any SDK or JDK.

## Putting a version on the parent's PC
- Do it for them. Never tell them to `git pull`: branches are rebuilt after a merge, so it fails.
- Godot must be closed first; ask, never close it. Only one session at a time may touch the folder. If several pull requests
  need playing, one session builds a single combined version.
- `git fetch origin`, stash changed tracked files (the editor rewrites project.godot), check that no local commit would be lost,
  check out the version, run `--import`, run the tests.
