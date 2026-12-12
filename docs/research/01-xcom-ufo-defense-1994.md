# Research: X-COM: UFO Defense (MicroProse / Mythos Games, 1994)

Mechanics come mainly from UFOpaedia, plus OpenXcom's reverse-engineered source (`Country.cpp`) for funding logic, plus Julian Gollop interviews for design intent. **[unverified]** marks claims we could not confirm against a primary source.

## Geoscape

- **Time:** a real-time globe with selectable time compression and a day/night terminator. Daylight at the landing site decides whether a ground mission happens at night.
- **Start state:** 1 base, 2 interceptors, 1 transport, 10 scientists, 10 engineers, 8 soldiers. Funding is about $6M/month.
- **Base building:** a 6x6 grid **[unverified]**. Every module must connect to the Access Lift.

  | Module | Cost | Build days |
  |---|---|---|
  | Living Quarters | $400k | 16 |
  | Laboratory (50 scientists) | $750k | 26 |
  | Workshop (50 space) | $800k | 32 |
  | Hangar (2x2) | $200k | 25 |
  | Small Radar | $500k | 12 |
  | Large Radar | $800k | 25 |
  | Hyper-Wave Decoder | $1.4M | 26 |
  | Psi Lab | $750k | 24 |
  | Defense batteries | $200k–$800k | 16–34 |
  | Mind Shield | $1.3M | 33 |
  | Grav Shield | $1.2M | 38 |

- **Base defense:** defense modules shoot at the incoming Battleship. If it survives, the fight is a ground battle **on a map generated from your own base layout**. Aliens enter through the Access Lift and hangars. A base with no soldiers fit to fight falls automatically.
- **Detection:** rolled every 30 minutes.
  - Small Radar: 1500nm, 10% per roll.
  - Large Radar: 2250nm, 20% per roll.
  - Hyper-Wave Decoder: 2400nm, 100%. It also reveals UFO type, race, mission and destination, so the upgrade is about **information** as well as range.
  - Same-type radars do not stack (a bug). The in-game text understates ranges by a factor of 5.
- **UFOs:**

  | UFO | Speed | Hull |
  |---|---|---|
  | Small Scout | 2200 | 50 |
  | Abductor | 4300 | 500 |
  | Terror Ship | 4800 | 1200 |
  | Supply Ship | 3200 | 2200 |
  | Battleship | 5000 | 3000 |

- **Mission types:** research, harvest, abduction, infiltration, base construction, terror (monthly), retaliation (against your bases), supply (to alien bases).
- **Infiltration:** a mission chain ending in two Battleships. If it succeeds, the country signs a pact with the aliens. Its funding drops to zero permanently and an alien base appears there.
- **Interception:** a stance-based real-time duel. Stances: Standoff, Cautious, Standard, Aggressive, Disengage.
  - Each stance sets the engagement range and missile reload rate.
  - Craft weapons span Cannon (10 dmg, 25% accuracy) through Avalanche and Stingray missiles, Laser, Plasma and Fusion Ball (230 dmg, 100% accuracy).
  - Hit chance is scaled by UFO size, from x0.8 (very small) to x2.0 (very large).

## Funding and score

- **Funding nations:** 16, each with randomized starting funding. The USA averages about $891k/month and Canada about $158k.
- **Monthly logic** (OpenXcom reconstruction), per country:
  - `good = xcomScore/10 + xcomActivity` and `bad = alienScore/20 + alienActivity`.
  - If one side exceeds the other by more than 30 and wins a random roll, funding moves 5–20% in that side's direction. Otherwise it holds.
- **Score sources:**
  - **Positive:** UFOs downed (100–1400), aliens killed (10–36), live captures (double the kill value), civilians saved (+30), alien bases destroyed (+500), research completed.
  - **Negative:** soldier deaths (scaling with rank), civilian deaths, lost craft, UFO activity left unchecked, alien bases, pacts (+150 to aliens), an ignored terror site (+1000 to aliens).
- **Game over:** any of the following.
  - Two consecutive months below a score threshold that depends on difficulty.
  - Ending two months more than $1M in debt.
  - Losing every base.
  - Failing the final mission.

## Research and manufacturing

- **Scientists:** 50 per lab. Each removes 1 hour from a project per hour. Project costs are hidden and randomized ±50%.
- **Tree:** Lasers → Plasma (needs a captured weapon plus its clip) → Fusion. Alien Alloys, Elerium, Power Source and Navigation → UFO Construction (Firestorm, Lightning, Avenger). Personal Armor → Power Suit → Flying Suit.
- **Live captures gate progress.** Story and progression are locked behind capturing aliens alive:

  | Captured alien | Unlocks |
  |---|---|
  | Navigator | Hyper-Wave Decoder |
  | Leader | The Martian Solution |
  | Commander | The path to the final mission |
  | Psi-capable alien | Psionics |

  This makes stun weapons and capture tactics required, not optional.
- **Manufacturing:** workshop space and engineers both limit output. Selling manufactured items, especially the Laser Cannon (about $2M/month per workshop), is a well-known exploit that undoes funding pressure.

## Battlescape

- **Time Units (TU):**
  - Walking costs 4–18 TU per tile, and diagonals cost 50% more.
  - Kneeling costs 4 and standing 8. Reloading costs 15.
  - Firing costs a percentage of max TU: snap shot, aimed shot or auto.
- **Accuracy:**
  - The base is soldier skill × weapon mode accuracy.
  - Modifiers: kneeling ×1.15, wounds −10% each, and current health scales accuracy down.
  - **Missed shots are real projectiles** that can hit anything along their path.
- **Reaction fire:**
  - Initiative = Reactions × (current TU / max TU). TU left unspent is the original's version of overwatch.
  - Each reaction shot lowers the shooter's initiative.
- **Line of sight:**
  - Soldiers see 20 tiles in daylight and 9 at night. Aliens see 20 tiles at all times. Flares light a radius of 9.
  - Gollop explicitly aimed for an *Alien*-style "monsters in the dark" feel.
  - The AI remembers the last position it saw you, then searches and flanks.
- **Destruction:**
  - Explosive damage falls off by 10 per tile.
  - Terrain takes half of the high-explosive (HE) value, falling off by 5 per tile.
  - Each tile part has an armor value: desert ground 5, UFO floor 80, 255 for indestructible.
  - Fire spreads over flammable tiles and smoke blocks sight.
- **Grenades:**
  - The timer is set in half-turns, and a grenade explodes only once it is on the ground.
  - Drop a primed grenade by dying and it explodes at your feet.
  - Proximity mines trigger on movement.
- **Map generation:**
  - Map size is 50×50×4 levels.
  - Maps are assembled from blocks out of terrain sets (farm, jungle, urban, desert, polar, Mars, bases).
  - Placement order is the X-COM craft first, then the UFO, then random fill.
- **Deployment:** soldiers exit down the transport ramp, a choke point Gollop wanted to feel high-stakes.
- **Inventory:**
  - Slots for hands, belt, backpack, legs and shoulders.
  - Carried weight is limited by Strength.
  - The original has an 80-item limit per craft.

## Soldiers

- **Stats:** TU, Stamina, Health, Bravery, Reactions, Firing, Throwing, Strength, Melee (hidden), Psi Strength (fixed, hidden until tested) and Psi Skill.
- **Stats grow through use.**
  - Successful hits raise Firing. Reaction shots raise Reactions.
  - Each surviving panic check gives a chance at +10 Bravery.
  - Gains taper above 11 actions in a mission. Each stat has a cap.
- **Ranks:** limited slots that depend on roster size. Commander needs 30 or more soldiers.
  - The highest-ranked soldier present softens morale loss (by 10% for a Sergeant up to 50% for a Commander).
  - Losing an officer amplifies morale loss.
- **Morale:**
  - Starts at 100.
  - Each friendly death costs (110 − Bravery)/5.
  - Below 50, a soldier rolls each turn to panic: freeze, flee or berserk.
  - Kills restore morale.
- **Wounds:**
  - Fatal wounds bleed 1 HP per turn.
  - Each medikit use closes one wound and restores 3 HP.
  - Days in hospital scale with HP lost.
- **Psi:**
  - The Psi Lab trains 10 soldiers at a time.
  - Attack = PsiStr × PsiSkill/50 − distance/2 + a random 0–55.

## Aliens

| Race | Profile |
|---|---|
| Sectoid | Fragile; leaders use psionics |
| Floater | Flies; poor accuracy |
| Snakeman | Slow, low reactions |
| Muton | Shock troops; high HP, weak to psionics |
| Ethereal | Psionic; flies |

**Terror units:**

| Unit | Notes |
|---|---|
| Cyberdisc | Explodes when it dies |
| Reaper | Melee only; weak to fire |
| Silacoid | Leaves a burning trail |
| Celatid | Lobs acid |
| Sectopod | Heavy armor; weak to lasers |
| **Chryssalid** | 110+ TU and several melee attacks per turn |

The **Chryssalid** is the standout: any hit turns the victim into a zombie, and killing the zombie hatches a new Chryssalid. Burning the body prevents the hatch. On terror missions this produces the game's most memorable horror.

## Why it is loved

- Permanent death for named soldiers you trained yourself.
- Procedural maps and AI. Gollop said he wanted no single dominant strategy.
- Fear of the unknown at night. Composer John Broomhall shifted the music's tempo so players never settled into it.
- Research makes the enemy understandable: captured items and aliens reveal the story.
- Tactical results feed strategic consequences.

## Widely cited flaws

- The difficulty bug: the game reverts to Beginner after the first battle.
- Obtuse UI and no tutorial.
- Unwinnable states after early mistakes.
- Inventory micromanagement and re-equipping every mission.
- Hidden or **wrong** in-game numbers (the encyclopedia misstates radar ranges and weapon stats).
- Tedious interception.
- Hunting the last alien on a map.
- RNG that rewards save-scumming.

## OpenXcom quality-of-life improvements (accessibility signals)

- **Saving:** quicksave, autosave and Ironman.
- **Equipment:** soldiers keep their loadouts, and you can copy and paste loadouts. A screen lists what is missing. The item limit is removed.
- **Movement:** a path preview showing TU cost, with click-to-confirm. Right-click cancels.
- **Globe:** radar coverage overlay, and a coverage preview when placing a base.
- **Inventory:** weight and accuracy shown. Armed grenades are marked.
- **Last-alien fix:** OXCE "bug hunt" mode reveals the remaining aliens after N turns.
- **Lesson:** fix information and friction problems before tuning difficulty.

## Key sources

- UFOpaedia pages: Alien Missions, Score, Country Funding, Accuracy, Morale, Reaction Fire, Time Units, Chryssalid, Psionics, Base Facilities, Base Defence, Experience, UFO Detection, Live Alien Research, Explosions, Battlescape Map Generation, Differences to X-COM (OpenXcom). https://www.ufopaedia.org
- OpenXcom source: https://github.com/OpenXcom/OpenXcom/blob/master/src/Savegame/Country.cpp
- Kotaku, "X-COM's beloved tactical gameplay took months to get just right": https://kotaku.com/x-com-s-beloved-tactical-gameplay-took-months-to-get-ju-1846500155
- PCGamesN, "The making of X-COM": https://pcgamesn.com/x-com-ufo-defense/the-making-of-x-com
- OpenXcom forum, bug hunt mode: https://openxcom.org/forum/index.php/topic,6586.0.html
