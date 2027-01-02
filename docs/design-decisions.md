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
| A tablet or phone is only ever for one player (2027-01-01) | The parent's decision, to keep the options simple: no versus or team there, even with two controllers. The PC keeps both. |
| Best of 3, 90-second rounds, 200 health each; more health wins on time-out | Carried over from Mech Brawler, where equal health makes any match-up fair. |
| The name is Titan Guard (2026-12-30) | The parent and the designer are happy with it. |
| Every mech has the same speed, jump, health and blaster for now | Claude's choice, so that a match is fair. To be replaced: see "Direction". |
| Weapon damage is not copied from Mech Brawler | It was tuned against robots: a knock-out took from one shot to 29 seconds. |

## Modular mechs (the parent's picks, 2026-12-31; steps 1 to 3 are built)
The parent wants melee weapons, special abilities, several weapons on a mech, mechs that differ, and upgrades.
- **Three places to fit things: left side, right side and back** (picture B; not chosen: arms plus shoulder mounts, or every
  part swaps). A side takes an arm, which punches or holds a melee weapon, or a weapon mount in its place. The back pack
  gives the special.
- **Each trigger works its own side:** RT the right, LT the left. Sprint moved to a click of the left stick to free LT. Y is
  kept for the special.
- **A blast may shove a mech** (the parent: "shoves are fine"). It can still steer, shoot, jump and dodge: nothing stuns or slows.
- **EVEN MATCH will be on by default:** a fight is fair whatever has been unlocked, and the skill is in choosing the mech and
  what it carries.
- **Mechs will differ** in lift (how much they can carry), speed, health and armour, with upgrades. No numbers are agreed.
- **The garage** (the parent, 2027-01-01, after seeing picture E's stacked list built): each player's mech stands big in the
  middle of its bay with a small selector beside each place it changes: the mech's name above, the two sides at its hips,
  the back under its feet. The mech turns round while the back is chosen. Nothing may hide the part being chosen.
  Behind the mechs (the parent's pick of two pictures): a worn hangar on PC, with steel tread plate turntables; the plain
  studio of the concept on the tablet. All mechs are seen from the same angle. Still to come: the bars (with step 4).
- **Any weapon on either side** (the parent's pick of three, 2026-12-31): left and right each carry a blaster, a rocket
  pod, a hammer or a fist, and two the same are allowed. Not chosen: no doubles, and the blaster fixed on the right.
  Built, not played. Claude's choices, all guesses: the fist is a quick, short, light jab with nothing to load; two
  hammers or fists take turns, so two lunges never add up; a blaster's arm stays on, a pod takes the arm's place; BACK
  shows EMPTY until step 5; the computer's mechs keep rockets and blaster; the fist borrows the hammer's sounds, quieter.
- **It has to pack a punch.** The designer loves big impacts, explosions, weapon effects and things that break, and some of
  Mech Brawler's effects ([list and pictures](mech-brawler-pvp-reference.md#guns)). The rule against rapid flashing holds: a
  blast swells and fades, and the camera dips once and never shakes.
- **An EFFECTS setting**, because the parent wants the PC to look its best and the tablet to stay fast, as commercial games do
  with video settings. The PC starts on MAX and the tablet on LOW. MAX is never made or offered on the tablet.
- **Build order, one playable step each:** 1 rocket pod on the left side, blasts, crates that break (built). 2 a hammer arm (built).
  3 the garage, with blaster, rockets, fist and hammer (built). 4 lift, speed, health and armour. 5 back packs and specials.
  6 upgrades and saving.
- Played by the parent (2026-12-31): "the feel of rockets and the shove is good". On the PC they want a more realistic
  rocket trail and explosions, with a MAX effects level that makes full use of a top graphics card.
- **MAX is look B of three** (the parent, 2026-12-31): a thin twisting trail, a sharp flash, a ring of dust, grey smoke that
  clears fast, and burning bits. It suits "the basic rocket launcher". A (a rolling fireball and a tall smoke column) and C
  (thick smoke that hangs about and can hide a mech) are kept for powered-up rockets and the artillery weapons to come.
  Played by the parent on the PC (2026-12-31): "rockets look amazing". Split screen and a long match are not judged yet.
  Claude's choices: a blast soon after another lights up less, so quick blasts never flicker, and the
  dust ring stops just past the blast's reach, so it doesn't promise more than the blast does.
- Claude's choices in step 1, guesses where the line above doesn't cover them: a rocket starts slowly and speeds up, so it can be dodged, and never curves, even
  on MAX. Four in a pod, and the reload button fills both weapons. Damage falls off with distance and cover stops a blast. A
  mech's own blast shoves it but doesn't hurt it. A crate takes eight blaster shots or one rocket nearby, and is back next
  round.
- **The hammer is the hammer fist** (picture A of three; the parent, 2026-12-31): the forearm is the handle. The booster
  hammer (C: rocket motors on the head) will be a power-up for it, and the long hammer (B: a hand grips a tall shaft) a
  legendary hammer. Built, not played.
- How it plays is Claude's proposal, shown with the pictures and not objected to; every number is a guess. The arm goes up
  first, so it can be seen and dodged. Then the swing throws the mech forward, because a hammer never reaches anyone who
  is shooting back, and the blow lands in front: big damage, a hard shove, no stun, and a crate breaks in one. The
  computer's mechs keep their rockets for now.
- **Melee is by sight** (the parent, after playing, 2026-12-31): the blow goes straight ahead of the mech's body, not to
  the crosshair. The camera looks past the mech's shoulder, so close up the crosshair's target is off to one side of where
  the hammer looks to land. The hammer is carried cocked, its head at chest height, because hanging by the hip it went
  through the legs. The parent liked the feel of the blow.
- **Everything is solid, and tested to be** (the parent, 2026-12-31, after the hammer went through a container): nothing
  may pass through cover or a mech, moving parts included, and each new part gets a test for it. A swung hammer stops
  where its head meets something and the blow lands there: on a container or a wall it rings off with a clang and sparks.

## Team mode, challenges and unlocks
The parent (2026-12-31) wants a two player team against the computer, and challenges for XP and items, alone or together.
- **Order:** team mode, then the garage, with the home screen being tidied alongside, then challenges.
- **A challenge is a fight through a big arena to a boss**, and the prize is the item that boss carries (the parent, 2027-01-01).
  The arenas are larger and varied, in the style of classic arena shooters, with weaker opponents on the way.
- **The first challenge is THREE DECKS** (picture A of three; the parent, 2027-01-01), with the opponents and boss of Mech Brawler's
  first level: Scrapper, Gunner, Bruiser and WRECKER-01. Its pictures are flat, so each was modelled again in 3D from them.
- **WRECKER-01 carries the booster hammer** (the parent's pick, 2027-01-01; not picked: a charge pack for the back, a missile rack).
  It is on show; winning and keeping it comes with the save.
- **Not every mech gets the same upgrades** (the parent, 2027-01-01). Some are common, strength and weight limit them all, and some
  only suit one style of mech: fast and light, defensive, the healer, and out-and-out tanks; some for range, some for melee.
- **THREE DECKS played well** (the parent, 2027-01-02) but "a little too easy and too short". It was then given about twice the
  opponents, which hit harder and rest less, and a tougher boss. That version is not played.
- **The boss is never alone** (the parent): two Scrappers land with WRECKER-01, and at half health it calls two Gunners and a Scrapper.
  They shut down when it is beaten. Its hammer strikes face first, with the motors behind (the parent saw it upside down).
- It is flat for now. Claude's choices: clearing a deck repairs half a player's health and gets a
  teammate up; everyone down starts again at the last gate, without limit or clock; two players meet one more Scrapper a wave
  and a tougher boss; opponents glow slowly before they attack and stop turning with the player, so a dodge beats every blow.
- **The framework comes first, with the mechs and weapons there are now.** Get it feeling right, then add more mechs, items and
  the playable Riftborn.
- **XP and levels as proposed**, and every mech has its own levels: every fight pays XP, win or lose; five levels, each giving one
  upgrade of about 5% to place; no coins or shop. The numbers are guesses.
- **No random drops**, at least for now: what a win gives is known before the fight. In Mech Brawler the designer was
  frustrated that the best weapons never came up.
- **Team mode is built, not played.** Proposed first and not objected to: a player who is knocked out can be restarted by the
  other, so nobody sits and watches; teammates can't hurt each other but blasts shove them; opponents share themselves out.
- Claude's choices, all guesses: 3 seconds right beside a mech restarts it, with 40% health, as often as you like, and
  the helper can fight on. The opponents' health and power were set so that computer-played teams win about as often as
  a computer-played single player. That says nothing about how it feels.

## Movement (settled)
- Turning, aiming speed and camera distance. Up/down aim is inverted by default, with a switch for each player.
- Jumps are massive metal: explosive take-off, fast drop, hard landing, never floaty. Early ones felt like low gravity.
- Sprint (a click of the left stick since 2026-12-31, not yet played; it was hold LT) has its own long, leaning stride with both feet off the floor: a sped-up walk "looked a little odd".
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
- The whole game feels tough, gritty and battle hardened (the parent, 2027-01-01): worn metal, rust, stains and hard
  light on PC, with realistic textures and lighting. The tablet keeps things simple, and speed comes first there.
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

## Home screen
- **The mechs stand on the deck beside a list of ways to play** (picture A; the parent, 2026-12-31). Not chosen: a picture card
  for each way (B), and the players face to face with FIGHT! in the middle (C). A new way to play is one more line.
- Everything else has a screen of its own: garage, settings, and the controls. Pause has the same settings.
- Claude's choices: AGAINST and SKILL show under both TEAM and 1 PLAYER and are one shared choice. The garage only holds
  the choices there were, until the real one replaces it. On the tablet the picture behind is drawn once, not all the time.
- The menu's font is Chakra Petch, whose licence (fonts/OFL.txt) allows it in a game.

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
