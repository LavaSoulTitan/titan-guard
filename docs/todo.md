# Open work

Delete a line when it is done, and record any decision in [design-decisions.md](design-decisions.md).

## To decide (the parent and the designer)
- Modular mechs ([the plan](design-decisions.md#modular-mechs-the-parents-picks-2026-12-31-step-1-is-built-and-not-yet-played)):
  the numbers for lift, speed, health and armour, and how upgrades are earned. Next to build: step 2, the hammer arm.
- Still free for melee and changing weapon: the right stick click and the D-pad. Y is kept for the special.
- Should the computer use Tanker?
- Should an empty gun reload by itself?
- Arena hazards (geysers, lightning, ice) were only ideas in the concept pictures. Wanted in 3D?
- The licence: the repository is public without one.

## To judge at the next playtest
- MAX aim assist with two players: can a dodge still beat it, and is it fair? Also on the tablet, with a thumb.
- LIGHT as the starting aim assist: helpful or sticky?
- One player against 2 and 3 opponents since they were made easier, and which skill level suits the designer.
- Leading a moving mech: do shots land where expected?
- Which look sensitivity suits the designer. If it is far from 100%, make that the normal speed.
- The hit's ring and the deeper footsteps, since both were redone.
- Tanker as a target: is its 3.4 m wide hit column fair?
- Rockets: can they be dodged? Is 30 damage with four in a pod right, is the 6.5 m blast the right size, and are both
  weapons at once too strong? Is the computer fair with them on each skill level?
- The shove: fun or annoying? It lifts a mech off its feet for about 0.15 s, when it can't jump or dodge.
- How a blast looks, the camera's dip, and the three new sounds (rocket, explosion, crate). Sprint on a click of the left stick.
- Crates: eight shots or one rocket. There are only four: more?
- Tablet: speed with blasts on EFFECTS LOW and FULL (unmeasured), and where ROCKET sits.
- Cover shoving mechs whose parts touch it: leaning on cover, turning beside it, Tanker crouching beside it. Does it feel right?
- Two mechs bumping: do they slip past each other easily enough, and is being nudged when you turn or crouch against a mech fair?
- The nine bump sounds (bash, tap, scrape on containers, steel and stone): right for each, and not too many?
- Tablet: button positions, reaching RELOAD, any blink at match start. Speed is unmeasured with 2 or 3 opponents and with two players.

## Known gaps
- The computer's mechs never crouch.
- Tablet: the cost of keeping parts out of cover and out of other mechs is unmeasured there.
- HARD does about a fifth more damage since reloading replaced overheating; EASY and NORMAL are unchanged (simulated fights).
- Only the Rustback and Tanker exist in 3D.
- The rocket pod reaches past the round body, so it pokes into tall cover beside it. Pull request 20 keeps every piece
  of a mech out of cover: once both are merged, check that the pod is one of them, and that a broken crate no longer counts.
- Only crates break. Barrels, barriers and containers don't yet.
- Video settings are EFFECTS, and PICTURE on the tablet. Not built: shadows, smoothing and resolution for the PC, and a
  choice for how hard a blast thumps the camera.
- The computer fires rockets but never dodges one on purpose. The left arm is hidden, not replaced by a part you can pick.

## Housekeeping
- `main` has no branch protection on GitHub, and merge commits are allowed although the rule is squash only.
