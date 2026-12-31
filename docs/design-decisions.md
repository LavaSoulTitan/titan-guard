# Design decisions

What was decided, by whom, and why. "Settled" means the parent played it and was happy: leave it alone unless they ask.
Things nobody has judged yet are in [todo.md](todo.md). Numbers are in scripts/tuning.gd.

## The game
| Decision | Why |
|---|---|
| Godot 4, not Unity (2026-12-28) | Already known from Mech Brawler, the Rustback model works in it, no account, and it can be tested in the cloud. Unity's strengths matter for bigger or online games. |
| Two players side by side; one player with the camera further back, whole mech in view | The parent's picks from concept pictures. Not chosen: top and bottom, a close camera. |
| Online play "perhaps in the future" only | It is a child's game. Don't design for it; ask the parent first. |
| Fire tablet as well (2026-12-30) | The parent asked. Touch controls are required. |
| Best of 3, 90-second rounds, 200 health each; more health wins on time-out | Carried over from Mech Brawler, where equal health makes any match-up fair. |
| The name is Titan Guard (2026-12-30) | The parent and the designer are happy with it. |
| Every mech has the same speed, jump, health and blaster for now | Claude's choice, so that a match is fair. To be replaced: see "Direction". |
| Weapon damage is not copied from Mech Brawler | It was tuned against robots: a knock-out took from one shot to 29 seconds. |

## Direction (the parent, 2026-12-30; nothing designed or built yet)
- **Next:** another weapon, and working out the mechanics below. How they work is open and may change.
- **Melee weapons and special abilities are wanted.** They need not work as they did in Mech Brawler.
- **Arms are modular parts, not fixed limbs.** An arm may hold a melee weapon or punch, or a weapon mount on the shoulder may
  replace it. A mech may carry several weapons, chosen on a character screen with slots for attachments.
- **Mechs will differ** in speed, strength (how much weapon they can carry), health, armour and so on, with ways to upgrade these.
- **It has to pack a punch.** The designer loves big impacts, explosions, weapon effects and excitement, and things in the arena
  that break. They love some of Mech Brawler's effects, above all those of its rarest weapons
  ([list and pictures](mech-brawler-pvp-reference.md#guns)). The rule against rapid flashing still holds.

## Movement (settled)
- Turning, aiming speed and camera distance. Up/down aim is inverted by default, with a switch for each player.
- Jumps are massive metal: explosive take-off, fast drop, hard landing, never floaty. Early ones felt like low gravity.
- Sprint (hold LT) has its own long, leaning stride with both feet off the floor: a sped-up walk "looked a little odd".
- Dodge: a low, fast hop, LB left and RB right (the parent's pick), always straight sideways. It shares one BOOST store with
  the sprint, so both come in short bursts. Both were added because the game felt "one paced".
- Crouch (B, tap on and off): the parent asked for a way to duck.
- Look sensitivity: a slider for each player (the parent asked), down to 10% for a child on a controller.

## Shooting
- Guns sit on the shoulder, never in the hands. The right stick only aims, because it also turns the camera; RT fires.
- Ammo and a reload button replaced overheating (the parent asked, 2026-12-30): 6 to 7 seconds of steady fire, endless reloads.
  Played: "all looks good". Claude's choices: 2 seconds to reload, X, an empty gun only clicks, and the barrel tips up so the
  other player sees their chance. With no cooling, a perfect knock-out takes 5.2 s instead of 7.
- Aim assist, each player's own choice, so the designer can have more help than the parent in the same match:
  - The parent picked "slow down near a target" plus "gentle pull"; LIGHT and STRONG do only that.
  - MAX (the parent asked for a stronger level with forgiving shots) also curves near misses in. Played in one player:
    "feels good", the curve is hardly noticed. Shots curve to where a mech is, not where it is going, so a dodge still wins.
  - Not for the mouse or the computer's mechs. It replaced a hidden help that bent near misses, so OFF really is off.
- A shot aimed beside a mech crosses the crosshair at that mech's distance, so leading a target looks right. Claude's
  choice, not the parent's; it used to pass up to a metre to one side.

## Computer opponents
- Each is dealt a different tactic, and only a rusher walks at the player. At first they all swarmed; later they spread out
  but still closed in. The parent asked for some to snipe, some to flank, and some to hide when badly hurt.
- They play by a player's rules: same buttons, stick turning speed, ammo and reload, no aim help.
- Three at once were too hard on every level, so in a group each has less health and weaker shots.

## Look and sound
- First arena: STEEL DECK, a cargo platform at sea, picked from four looks (the others: Volcanic, Crystal, Frost).
  Settled: runs smoothly, floor and cover read well, the mech feels solid.
- Floors read as flat ground: no raised cracks or painted shadows, and never blur a texture to smooth it.
- Cover is mirrored so it is fair, and turns see-through when it hides a player's own mech, on that player's half only.
- Arenas are battlegrounds: no audience or grandstand.
- The arena wall is 3.5 m so shots fly out to sea; an unseen fence keeps mechs in (Claude's choice).
- Sound is NOT arcade-like. It conveys feel, energy and impact: thumps, struck metal, air, grit. No beeps, zaps or jingles.
  Footsteps are deep, never tinny. A hit keeps its clear ring, because that tells you that you hit; a duller one was
  tried and undone.
- Any borrowed recording must be CC0, because the repository is public.

## Mechs
- **Rustback**: the first mech. It keeps its arms until modular arms are designed.
- **Tanker** (the designer's idea and name): two big triangular tank tracks in place of legs, picked over four small tracks
  and legs ending in tracks. Settled: driving and crouch. To jump, the tracks tip down at the front and push off (the parent
  asked), and the track sound was made clearer; both played, "all looks good".
- No part of a mech passes through cover or the wall (the parent: "including shoulders and arms"). Cover shoves the
  mech aside instead, so a mech stands a little further from cover than its round column did, and turning beside cover
  can move it. Tanker's widening crouch stays: cover slides it aside as its tracks slide out, and where there is no
  room it stands back up. Aiming is never held back.
- Two mechs never overlap either (the parent: "should not be able to overlap or clip in any way"). The one that moved,
  turned or crouched into the other is shoved back, so a mech cannot push another about, and two that meet glance off
  and slip past instead of jamming. A mech cannot stand on another's head. Not played yet.
- Bumping into cover is heard, by what it is made of and how hard: a bash at speed, a tap when slow, a scrape along it
  (the parent asked). Containers boom, the steel wall and crates clank, stone barriers thud.
- New mechs are modelled for the game first, as solid parts with real joints, with a triangle limit set before modelling.
  That keeps 3D printing possible later. Pins, sockets and fit checks wait until there is a printer: they took a good share
  of the work on Tanker and players never see them.
- Models should be a little more detailed and realistic than the Rustback. Spend it where players look: the outline, the
  back and the moving parts. A gun on a model stays a plain solid toy shape.
