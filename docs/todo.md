# Open work

Delete a line when it is done, and record any decision in [design-decisions.md](design-decisions.md).

## To decide (the parent and the designer)
- Modular mechs ([the plan](design-decisions.md#modular-mechs-the-parents-picks-2026-12-31-steps-1-to-3-are-built)):
  the numbers for lift, speed, health and armour, and how upgrades are earned. Next to build: step 4.
- The hammer: should the computer's mechs in a match carry one?
- Challenges, next: winning the booster hammer and a save that is hard to wipe; then the walkway and the raised landing pad (the
  computer finds its way on a flat grid, so ramps are new work); then XP and mech levels. Which upgrades suit which style of mech?
- Does the designer like how the Scrapper, Gunner, Bruiser and WRECKER-01 look in 3D?
- Still free for melee and changing weapon: the right stick click and the D-pad. Y is kept for the special.
- Should the computer use Tanker?
- Should an empty gun reload by itself?
- Arena hazards (geysers, lightning, ice) were only ideas in the concept pictures. Wanted in 3D?
- The licence: the repository is public without one.

## To judge at the next playtest
- Graphics memory: with little free (other programs held 19 of 24 GB on the parent's PC) the game can drop to 17 frames a
  second after a change of screen. The home screen's picture was shrunk for it; the match itself (1.2 GB at 4K) was not.
  The parent also saw a flash of colours as a match starts; not found yet, perhaps the same thing.
- The garage's hangar (unplayed, PC): does it look gritty and real enough, are the mechs well lit, and does it stay smooth?
  Its haze and mirror puddles are not measured on the PC. The studio on the tablet is not measured either.
- The home screen (unplayed): is it easy to find things with a controller, and with a finger? How long the tablet takes to show it.
- THREE DECKS, longer and harder (unplayed): right now? Is the boss with its helpers too much at once? Computer-played mechs, which aim better than people, clear it in two and a
  half to three minutes, up from one and a half. Is the glow before an attack easy to see, is WRECKER-01 exciting, and is it clear where to go? The speed on the
  tablet, and in split screen on the PC, is not measured.
- Team mode (unplayed): too easy or too hard with 1, 2 and 3 opponents; whether 3 seconds, 40% health and no limit on
  restarts feel right; whether the ring is easy to follow; the restart sound; whether shoving each other is fun or annoying;
  and the speed with five mechs in two views.
- MAX aim assist with two players: can a dodge still beat it, and is it fair? Also on the tablet, with a thumb.
- LIGHT as the starting aim assist: helpful or sticky?
- One player against 2 and 3 opponents since they were made easier, and which skill level suits the designer.
- Leading a moving mech: do shots land where expected?
- Which look sensitivity suits the designer. If it is far from 100%, make that the normal speed.
- The hit's ring and the deeper footsteps, since both were redone.
- Tanker as a target: is its 3.4 m wide hit column fair?
- Rockets: are both weapons at once too strong, and is the computer fair with them on each skill level?
- The camera's dip, the three new sounds (rocket, explosion, crate), and sprint on a click of the left stick.
- Crates: eight shots or one rocket. There are only four: more?
- Any weapon on either side (unplayed): two blasters or two pods against one of each, whether two hammers are too strong,
  the fist (18 damage, 0.44 s a jab, reach), and how each pair looks on both mechs.
- The hammer fist (unplayed): the wind-up (0.35 s), the lunge (about 4 m), its reach, 45 damage and the shove; whether a
  dodge beats it in a real fight; the two new sounds; how the arm looks at rest on each mech.
- EFFECTS MAX on the PC (the parent likes how it looks): the speed in split screen with several mechs firing, and whether
  the first rocket of a match stutters.
- Tablet: speed with blasts on EFFECTS LOW and FULL (unmeasured), and where ROCKET sits.
- Cover shoving mechs whose parts touch it: leaning on cover, turning beside it, Tanker crouching beside it. Does it feel right?
- Two mechs bumping: do they slip past each other easily enough, and is being nudged when you turn or crouch against a mech fair?
- The nine bump sounds (bash, tap, scrape on containers, steel and stone): right for each, and not too many?
- Tablet: button positions, reaching RELOAD, any blink at match start. Speed is unmeasured with 2 or 3 opponents.

## Known gaps
- The computer's mechs never crouch.
- Tablet: the cost of keeping parts out of cover and out of other mechs is unmeasured there.
- HARD does about a fifth more damage since reloading replaced overheating; EASY and NORMAL are unchanged (simulated fights).
- Of the mechs to play, only the Rustback and Tanker exist in 3D.
- Only crates break. Barrels, barriers and containers don't yet.
- Video settings are EFFECTS, and PICTURE on the tablet. Not built: shadows, smoothing and resolution for the PC, and a
  choice for how hard a blast thumps the camera.
- The computer fires rockets but never dodges one on purpose, and never carries or dodges a hammer.
- The hammer is only checked for cover and mechs from the moment the blow starts down: raised over the head it is not.
- On the tablet's own screen the two big buttons' words follow player 1's choices.
- With no blaster or pod, the crosshair still shows, though a hammer and a fist ignore it. The fist has no sounds of its own.
- A fist can't reach cover to be stopped by it while the mech carries a blaster: the barrel keeps the mech further off.

## Housekeeping
- `main` has no branch protection on GitHub, and merge commits are allowed although the rule is squash only.
