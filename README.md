# Titan Guard

A 3D mech-versus-mech game made with Godot 4 for a Windows PC. Two players share one
screen, side by side, with an Xbox controller each, against each other or as a team against the computer. Or one player
fights the computer.

This is an early playable test in the first arena, a cargo platform at sea, to find out whether the cameras, controls and
opponents feel right. There are two mechs to pick from: the Rustback, which walks, and Tanker, which drives on two
triangular tank tracks. The computer's mechs are Rustbacks in different paint.
More mechs, weapons and arenas come later.

## Play it
1. Open Godot 4.7.2, choose **Import**, and pick `project.godot` in this folder.
2. Switch on the controllers. The first one switched on is player 1.
3. Press **F5**. F11 makes it full screen.

| | Controller | Keyboard and mouse (player 1) |
|---|---|---|
| Move | Left stick | W A S D |
| Aim | Right stick | Mouse |
| What the right side carries | RT | Left button |
| What the left side carries | LT | Right button |
| Reload | X | R |
| Jump | A | Space |
| Sprint | Click the left stick; it lasts until you let the stick go | Hold Shift |
| Dodge left, right | LB, RB | Q, E |
| Crouch, stand up | B | C |
| Pause | START | Esc |

Sprinting and dodging use the same BOOST bar, bottom right. A full bar is about two and a half seconds of
sprinting, or two quick dodges, and it fills again after a short rest.

Crouched, the mech is about a metre lower and slower, so shots at its head go over and a single container hides it.
Jumping, sprinting or dodging stands it up again.

## Pick a mech
Both players' mechs stand on the home screen. Choose **GARAGE** there to change them. The selector above a mech picks which one, and
**LEFT SIDE** and **RIGHT SIDE** are what it carries on each side: a blaster, a rocket pod, a hammer or a fist, in any
pair, two the same if you like. Each trigger works its own side. **BACK** is empty for now, and the mech turns round while you are on it. **DONE** leaves the garage. The choices are remembered. On the tablet's touch screen there is one mech.

- **RUSTBACK** walks on two legs.
- **TANKER** drives on two tank tracks. The tracks turn to the way it drives while its body keeps aiming, and when it
  crouches they slide apart and the body sits down between them. To jump, its tracks tip down at the front and push off the floor. It is wider, so it is easier to hit and fits
  through fewer gaps. Its tracks stop shots, wherever they are. Crouching beside cover slides it aside to make room for
  its tracks; where there is no room it stands back up.

No part of a mech goes through cover, the wall or another mech: they shove it aside. Bumping into them is heard,
louder the harder it hits.

Both have the same speed, jump, dodge, health and blaster, so a match between them is fair. If both players pick the
same mech, player 2's is painted another colour.

## Settings
Choose **SETTINGS** on the home screen or the pause screen. Left and right change a choice, A gives the next one, and B goes
back. **SHOW THE CONTROLS** lists every button.

**UP / DOWN AIM** starts inverted (stick up looks down). Each player can change it.

**LOOK SENSITIVITY** is a slider for each player: how fast the stick or the mouse turns the view.
Highlight it and push left for slower or right for faster (10% to 200%, 100% is the normal speed), or drag it with the mouse.

**AIM ASSIST** is each player's own choice: OFF, LIGHT, STRONG or MAX. The crosshair slows down near an
opponent and is gently drawn to them. On MAX, near misses also curve in. It works with controllers and touch, not the mouse.

**SOUND** switches between loud, medium, quiet and off.

With one controller, player 2 has it and player 1 uses the keyboard and mouse.

## Fire tablet
`tools\build_android.ps1` makes the tablet app. It is played with touch:
- **Left thumb:** move. The stick appears where the thumb lands; push well past its ring to sprint.
- **Right thumb:** drag anywhere to aim. FIRE, ROCKET (or HAMMER), RELOAD, JUMP, CROUCH and the two DODGE arrows are buttons, and you can drag from them too.
- The pause button is next to the clock. **PICTURE** in the settings chooses FAST, MEDIUM or SHARP.
  **EFFECTS** starts on LOW there.

The tablet is for one player: 1 PLAYER, CHALLENGE and PRACTICE. A connected controller replaces the touch controls.

## Rules
Best of 3 rounds, 90 seconds each, 200 health. Knock the other mech out, or have more
health when the time runs out. The blaster holds 32 shots, about six and
a half seconds of firing. Press reload to fill it again, at any time: it takes 2 seconds, in which it can't fire, and you can
do it as often as you like. An empty blaster only clicks until you reload.
An orange X shows where cover will stop your shot before it reaches the crosshair.

A rocket pod holds 4 rockets, and the same reload button fills it in 3 seconds. A rocket starts
slowly and speeds up, so it can be dodged. Where it lands it does up to 30 damage, less the further away a mech is and
none beyond 6.5 metres or behind cover, and it shoves every mech near it, yours too. Crates break after eight blaster shots or
one rocket nearby, and are back next round.

A hammer takes the place of a hand. Its trigger raises it, then the
swing throws your mech about 4 metres forward and the blow lands straight ahead of it, on what is in front of the mech itself (not the
crosshair) within about 7 metres: 45 damage, a hard shove, and one blow smashes a crate. You can see it coming, so a dodge gets clear. Hold the trigger to
keep swinging; two hammers take turns.

A fist is a quick, short jab: 18 damage and a small shove, with nothing to reload.

**EFFECTS** in the settings chooses how much fire, smoke and wreckage a blast throws out: LOW, FULL or
MAX. MAX is for a PC with a strong graphics card: rockets leave thin lines of smoke, and blasts are a flash, a ring of dust and
drifting smoke. The tablet has LOW and FULL.

## 2 players
**2 PLAYERS** is a match against each other. **TEAM** is both of you against the computer, with the same AGAINST and
SKILL choices as 1 PLAYER (below).
- The computer's mechs share themselves out between you, and are tougher than against one player (360, 200 or 140 health
  each for 1, 2 or 3 of them).
- You can't hurt each other. A blast or a hammer still shoves your teammate.
- Knocked out, a mech shuts down where it stands. A ring shows its teammate the way: stand right beside it for 3 seconds
  and it is up again with 40% of its health. You can move and shoot meanwhile. Walk away and the ring runs back down.
- The round is lost only when you are both down, and won when every opponent is. If time runs out, the side with more of
  its health left wins, and a mech that is down counts as none.

## 1 player
**1 PLAYER** is a match against the computer, with the same rules. Two buttons under it choose:
- **AGAINST: 1, 2 or 3 MECHS.** More of them have less health each (200, 110 or 70)
  and weaker shots.
  You win the round by knocking them all out.
- **SKILL: EASY, NORMAL or HARD.** Better ones aim ahead of you, react faster and hide
  behind cover when hurt. On EASY and NORMAL only one of them fires at a time.

Each opponent is dealt a different tactic at random every round (rush in, snipe from
far away, get round to where you aren't looking, guard a spot, or skirmish), changes it now and then, comes round a different side of the arena, and spreads
out round you so the group doesn't fight as one clump. Most of them run away and hide when badly hurt, on every
skill level, then come back to snipe.

A curve round the crosshair shows which side a shot that hit you came from (top = in front).

**CHALLENGE** is a fight through a big arena to a boss, for one player or two together (on the tablet, one). In THREE DECKS:

- Beat everything on a deck and its gate opens. Go through it, both of you, and the next deck starts.
- Scrappers run up and claw, Gunners charge up and fire from a distance, Bruisers hit hard. WRECKER-01 waits on the landing pad
  with its booster hammer and two Scrappers: it strikes up close, and from further off it rams or fires rockets. At half health it
  calls for more help. Beat it and its helpers shut down too.
- They all glow before they attack. That is the moment to dodge.
- Clearing a deck repairs half your health and gets a teammate up again. If everyone is down, you start again at the last gate.

**PRACTICE** has three targets that don't shoot back.
