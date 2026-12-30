# Mech Brawler PvP reference

> **A snapshot of Mech Brawler, not Titan Guard's rules.** It describes the 2D game as its code stood on 20 December 2026
> and was written on 28 December 2026, before Titan Guard was built. Where it differs from [CLAUDE.md](../CLAUDE.md) or
> `scripts/tuning.gd`, those win. The "keep, change, leave behind" table is advice from that date, not decisions.

The match rules, arenas and aiming lessons are ready to reuse. Weapon damage is not: at equal health, a round can last anywhere from one shot to 29 seconds of perfect aim, so 3D needs its own balance pass.

Everything here was read from the code and notes on the main branch of [mech-brawler](https://github.com/LavaSoulTitan/mech-brawler) at commit 966f8ec (20 December 2026). Nothing was run or played for this document. The repository calls most of its own numbers guesses.

## Recommended: keep, change, leave behind

| Keep | Change for 3D | Leave behind |
| --- | --- | --- |
| Best of 3, 90-second rounds, health share decides a time-out | Damage per weapon, set for mech against mech from the start | The lane rule (hits only connect in the same lane) |
| Even Match: both mechs on 200 health | Specials that hit only along a lane: give them a real 3D shape | Robot damage multiplied up to hurt mechs |
| Straight shots from the real muzzle, blocked only by what they touch | Freeze: add a gap before a mech can be frozen again | The Steel Deck grandstand and crowd |
| Light aim help, so a side-step dodges | Whether Titans may fire over tall cover | Gold, loot boxes and levels inside PvP |
| Shots make a mech flinch but never stun it | How the player aims up and down | Tricks for seeing depth on a flat picture |
| Mirrored random cover, with tall and low pieces |  |  |

## Match rules

| Rule | Default | Options |
| --- | --- | --- |
| Rounds | Best of 3 | Best of 1, 3 or 5 |
| Round time | 90 seconds | 30 to 300 seconds, in steps of 15 |
| Health | Even Match on: 200 each | Off: each mech’s own health |
| Damage between mechs | 100% | 10% to 100%, in steps of 5. Hazards are not scaled |
| Mode | Duel | Zone Control |
| Twist | None | Low Gravity, Turbo, Mob Frenzy, Random |
| Arena | Steel Deck | Volcanic, Crystal, Frost, Random |

- **Time out:** the mech with the larger share of its health wins. Equal shares are a draw.
- **Special meter:** starts each round at 50 of 100 and gains 3 a second. A landed punch adds 4. Most specials cost 50, then rest for 4 seconds.
- **Rewards:** none. The game saves matches won and winning streaks, and shows hits and damage at the end.
- **Zone Control:** standing alone in the ring scores 5 points a second, and 100 wins the round. The zone moves every 12 seconds. A knock-out gives the other side 10 points, and the mech returns after 3 seconds.
- **Low Gravity:** gravity is 45% of normal.
- **Turbo:** mechs move 1.4 times faster and the meter fills twice as fast.
- **Mob Frenzy:** four robots run in every 8 seconds, with at most eight in the arena. They attack both mechs.

## Weapon balance

The imbalance comes from how PvP was added. Weapons were tuned for robots with 4 to 10 health. PvP then multiplies melee and explosions by 4, and shots by 2.

Times below are calculated for 200 health with every shot landing, including overheating and burning. Real fights take longer because shots miss.

| Weapon | Tier | Time to knock out |
| --- | --- | --- |
| Nuclear Cannon | Mythical | One direct hit (480 damage) |
| Blazing Breath (Dreadblaze) | Built in | 1.8 s |
| Inferno Rack | Mythical | 2.0 s |
| Fire Breath (Dreadferno) | Built in | 2.8 s |
| Inferno Beam | Legendary | 3.2 s |
| Scrap Shotgun, close up | Common | 3.3 s |
| Void Warper | Mythical | 3.4 s |
| Thunderstrike | Mythical | 4.0 s |
| Rocket Launcher | Rare | 5.4 s |
| Glacier Fang | Mythical | 7.3 s |
| Machine Gun | Common | 9.5 s |
| Rail Gun | Legendary | 17 s |
| Arm Blaster (starter gun) | Starter | 22 s |
| Sonic Boomer | Rare | 29 s |

- **Even Match evens health only.** Guns, punch power, speed and specials still differ.
- **Glacier Fang can stun-lock.** Each hit freezes a mech for 0.8 seconds, and the gun fires every 0.38 seconds without overheating for a long time. That breaks the rule that shots never stun.
- **The set bonuses double damage.** Inferno with its Blade and Beam, and Glacior with the Glacier Fang, both get this in PvP. Glacior’s set also cuts damage taken by a quarter.
- **Weapon list:** 26 collectable guns, the starter blaster, 4 creature breaths and 9 melee weapons. Guns overheat instead of running out, except the Nuclear Cannon, which uses cores.
- **Best first weapons for the prototype:** Arm Blaster, Scrap Shotgun and Rocket Launcher. They cover steady fire, close range and slow explosive shots.

## Mechs

Health applies only when Even Match is off. Speed, punch and jump are multiples of Rustback. Damage is what the special does to the other mech in PvP.

| Mech | Tier | Health | Speed | Punch | Jump | Special and its PvP effect |
| --- | --- | --- | --- | --- | --- | --- |
| Rustback | Common | 100 | 1.0 | 1.0 | 1.0 | Ground Ripper: wave along the ground, 16 |
| Sparrow-X | Common | 80 | 1.3 | 0.9 | 1.1, double | Afterburner Dash: 12, then a sonic boom, 8 |
| Grunt MK1 | Common | 140 | 0.8 | 1.2 | 0.9 | Crater Slam: all round, 12 |
| Stormcaller | Rare | 110 | 1.0 | 1.0 | 1.0 | Storm Call: lightning from above at range, 16 |
| Viper Frame | Rare | 95 | 1.2 | 1.5 | 1.05 | Twin Fang: close bite, 28 plus venom |
| Ironclad | Rare | 180 | 0.85 | 1.2 | 0.9 | Bulwark: cannot be hurt for 5 s, 8 as it starts |
| Medic | Rare | 200 | 1.0 | 0.9 | 1.0 | Life Drain: steals 10 health, three times |
| Phoenix Prime | Legendary | 150 | 1.15 | 1.6 | 1.15 | Phoenix Rising: ring of fire, 20 plus burning. Revives once a round |
| Specter Zero | Legendary | 130 | 1.3 | 1.6 | 1.1, double | Ghost Protocol: cannot be hit for 5 s, double punches, then 16 |
| Colossus | Titan | 300 | 0.75 | 2.2 | 0.85 | Titanfall: wide slam, 32 |
| Leviathan | Titan | 240 | 1.0 | 1.8 | 1.0 | Aegis: shield for 6 s, 20 as it opens |
| Inferno | Mythical | 300 | 1.05 | 2.4 | 1.1, double | Eruption: 48 plus burning. Two uses, recharged by Inferno weapons |
| Rift Titan | Mythical | 260 | 1.35 | 2.2 | 1.25, double | Rift Storm: up to 15 homing blobs, 28 each |
| Glacior | Mythical | 320 | 0.95 | 2.3 | 1.0 | Absolute Zero: 10 and a 0.8 s freeze |
| Dreadferno | Riftborn | 220 | 0.95 | 1.7 | 0.95 | Dread Beam: about 190 if the target stays in it |
| Dreadblaze | Riftborn | 320 | 1.0 | 2.4 | 1.0 | Blaze Lance: about 380 if the target stays in it, then 48 |
| Shivertail | Riftborn | 170 | 1.25 | 1.3 | 1.15, double | Glacier Rush: ice dash, 8 and a 0.8 s freeze |
| Voltwing | Riftborn | 190 | 1.1 | 1.5 | 1.2, glides | Thunder Dive: leap and crash, 36 |

- **Rift Storm rarely lands in full.** A mech cannot be hit again for 0.2 seconds after a punch or special.
- **The Riftborn carry no weapons.** They fight with claws and a breath attack.
- **Punch combo:** two quick jabs, then a finisher that knocks the other mech down. For Rustback with bare fists that is 4, 4 and 8.
- **Placeholder names:** Glacior, Shivertail, Voltwing and Dreadblaze were invented by Claude, and the designer may rename them.

## Arenas and hazards

Hazards hurt both players equally and give a warning first, except the lava cracks, which are always there.

| Arena | Cover | Hazard |
| --- | --- | --- |
| Steel Deck | Stacked containers, barriers, crates, drums and barrels. All breakable | None |
| Volcanic | Rock slabs and basalt. Breakable | Three lava geysers: 1.5 s warning, 1 s eruption, about 48 damage in all. Floor cracks: 3 damage every 0.3 s, avoided by jumping |
| Crystal | Crystal walls, spires and clusters. Cannot be broken | Lightning every 2.5 to 4.5 s: 1.4 s warning, 22 damage |
| Frost | Ice pillars and snow rocks. Breakable | Five slippery ice patches. Wind gusts push both mechs for 3.5 s after a 1.5 s warning |

- Layouts are new each battle and mirrored through the middle, with 3 or 4 pieces on each side.
- Every layout has at least one tall and one low piece.
- Breakable cover takes 45 to 80 damage and shows four stages of wear.

## Movement and size, as 3D starting points

Measured in Rustback heights, these can be used at any 3D scale.

| Measure | 2D value | In Rustback heights |
| --- | --- | --- |
| Rustback height | 225 units | 1.0 |
| Titan height | 320 to 370 units | 1.4 to 1.6 |
| Running speed | 300 units a second | 1.3 a second |
| Jump height | 129 units, 0.63 s in the air | 0.6 |
| Arena floor | 2560 by 810 units | 11.4 by 3.6 |
| Starting distance | 2040 units | 9 |
| Arm Blaster shot speed | 900 units a second | 4 a second |
| Tall cover | 266 to 310 units | 1.2 to 1.4 |
| Low cover | 95 to 150 units | 0.4 to 0.7 |

The 2D arena is a long strip because it had to fit one screen. A 3D arena probably wants to be closer to square.

## Aiming lessons

1. A shot is one straight line from the real muzzle tip. Judging it from the feet felt wrong when the parent played it.
2. Cover blocks a shot only where the shot meets it. In 2D, invisible padding stopped shots that looked clear.
3. Cover beside or behind a mech must not swallow its own shots. A gun pushed through thin cover must not fire past it either.
4. Aim help is light. It narrows from 20 degrees up close to 5 degrees across the arena, and never pulls a shot into cover.
5. Shotgun-style fans keep their spread. Aim help turns the whole fan.
6. A bigger mech is a bigger target.
7. Piercing shots still stop at cover. Three beam specials are the exception.
8. Every shot has a solid black shadow on the floor, which helps judge where it is.
9. The gun tilts up or down by itself towards the target, so the stick only aims around. This suits a shared camera and needs a fresh decision for split screen.

## A trap in the Mech Brawler notes

Its notes say pull request 194 (real shot heights, tall cover, flinch) is still open. It was
[merged on 20 December 2026](https://github.com/LavaSoulTitan/mech-brawler/pull/194), so that work is in its main branch.

## Sources

- [PvP notes](https://github.com/LavaSoulTitan/mech-brawler/blob/966f8ec/docs/architecture.md), from the heading “PvP arena”
- [Aiming analysis](https://github.com/LavaSoulTitan/mech-brawler/blob/966f8ec/docs/concepts/pvp_aiming/ANALYSIS.md)
- [Design decisions](https://github.com/LavaSoulTitan/mech-brawler/blob/966f8ec/docs/design-decisions.md)
- [Mech table](https://github.com/LavaSoulTitan/mech-brawler/blob/966f8ec/scripts/mechs.gd), [weapon table](https://github.com/LavaSoulTitan/mech-brawler/blob/966f8ec/scripts/weapons.gd) and [shot table](https://github.com/LavaSoulTitan/mech-brawler/blob/966f8ec/scripts/player_shot.gd)
- [PvP damage rules](https://github.com/LavaSoulTitan/mech-brawler/blob/966f8ec/scripts/rival.gd)
