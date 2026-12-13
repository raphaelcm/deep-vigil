# Deep Vigil: High-Level Game Spec

> **Status:** Draft v1.0, for review and iteration. Decisions so far are in §14.
> **Working title:** *Deep Vigil* (formerly *Planetary Defense*). The player's force is **Vigil**. Other names (aliens, craft, technology, Meridian) are still placeholders.
> **Research behind this spec:**
> - [X-COM: UFO Defense (1994)](research/01-xcom-ufo-defense-1994.md)
> - [Firaxis XCOM / XCOM 2](research/02-firaxis-xcom-2012-2017.md)
> - [Film, TV and fiction references](research/03-film-tv-references.md)

---

## 1. Vision

**One line:** a single-player alien-invasion strategy game. It combines the depth and systemic chaos of the 1994 original with the readability of the Firaxis remakes, and is told through the grime, dread and gallows humor of space marines fighting a hive.

**Pillars.** Every feature must serve at least one. A feature that serves none is cut.

1. **Your soldiers are people.** Named, voiced through barks, scarred, tired and bonded. Losing one should hurt.
2. **Fear of the unknown.** Darkness, motion-tracker pings, aliens you haven't identified yet. Information is earned, by research, captures, sensors and scouting.
3. **The world is breakable.** Walls blow open, floors collapse, acid eats cover, fires spread. Missed shots hit something.
4. **Every choice is readable.** Deep systems, transparent presentation. The player always knows what an action will cost and what could happen. No hidden dice.
5. **The war pushes back.** The aliens escalate, nations lose faith, and costs pile up. Comebacks are hard but possible.
6. **Turn alien technology against them.** Research is the turning point of the war, and every breakthrough has a price.

**What it is not:**
- A multiplayer game.
- A live-service game.
- A remake of any existing game: no copied names, units, maps or art. It is a game in the genre.
- Photorealistic.

---

## 2. Target experience and accessibility

**Audience.** Lapsed X-COM fans with less free time than in 1994, and newcomers who have played Firaxis XCOM.

**Session shape.**
- A tactical mission takes 20–40 minutes.
- A campaign runs about 25–40 hours on normal difficulty, with shorter and longer campaign lengths available.
- Saving is allowed at any time outside Ironman.

**Accessibility commitments.** These are first-class features, not polish.

- **Separate difficulty axes, not a single dial:**
  - *Tactical:* alien stats and AI aggression.
  - *Strategic:* funding, escalation speed.
  - *Attrition:* recovery time, injury severity.
  - *Ironman:* on or off.
- **Story-friendly options:**
  - *Tactical rewind:* undo the last action, limited charges per mission, off by default in Ironman.
  - *Second Chance:* a soldier's first death becomes a critical wound instead.
- **Honest numbers:**
  - The hit chance shown is the real hit chance. The encyclopedia lists real stats.
  - Optional luck smoothing (see §5.4) is disclosed by name, never hidden.
- **Preview everything before commit:**
  - Movement path with action-point cost.
  - Shot odds with a modifier breakdown.
  - Grenade blast radius, plus which cover it will destroy.
  - Reaction-fire danger tiles.
- **Remove repetitive work:**
  - Persistent loadouts with auto-restock.
  - One-click "sell surplus".
  - Batch manufacturing.
  - Auto-resolve for routine interceptions, with the odds shown.
- **Presentation:**
  - Full remapping. Mouse-only play and keyboard-only play are both possible.
  - Scalable UI text. Colorblind-safe palettes, with shape-coded team markers as well as color.
  - Subtitles for all barks.
  - Optional reduced gore and reduced flashing.
- **Teaching:** a playable prologue mission teaches the basics. After that, contextual tips, with no long scripted tutorial.

---

## 3. Setting and story

### 3.1 Premise

It is the near future, about 2040, in a used-future world with orbital industry already underway. Unexplained disappearances and "meteor" strikes rise sharply, and then a conventional military response to a landing site ends in a massacre on live broadcast. (This is the prologue mission. It draws on the beach-landing disaster in *Edge of Tomorrow* and the failed first contact in *Independence Day*.)

From that wreckage a coalition of nations founds a small covert multinational force. It is called **Vigil**. Its soldiers are *Vigilants*, its bases are *Watches*, and its command callsign is *Vigil Actual*. It is funded by an oversight body, placeholder name **the Directorate**, and is equal parts elite unit and political scapegoat. (This draws on *UFO* (1970) and the original X-COM.)

### 3.2 The enemy: "the Brood Concord" (placeholder)

The invaders are not a single species. They are a **hive ecology** run by a small ruling caste, with client species and engineered bioforms. The design starts from their ecology: they **seed** worlds. Each Earth mission type serves one stage of a breeding and terraforming cycle, so every alien behavior has a reason players can eventually understand.

| Stage | What the aliens are doing | What the player sees |
|---|---|---|
| Survey | Scouting and sampling | Small craft, abductions, cattle mutilations |
| Harvest | Collecting biomass and genetic stock | Harvest and abduction missions, missing towns |
| Infiltration | Human proxies and pacts with governments | Nations quietly defecting, infiltrator units |
| Seeding | Planting nests, spreading alien growth ("the Bloom") | Infested zones on the globe, hive missions |
| Conversion | Terraforming whole regions | Late-game maps of mutated alien terrain |

### 3.3 Campaign arc

Five acts. The pacing is driven by player progress and alien escalation, not by a fixed calendar.

1. **First Contact:** denial, scattered incidents, aliens we can't identify. Weapons are conventional.
2. **Open War:** terror attacks on cities, nations wavering, the first captures and autopsies.
3. **The Bloom:** nests appear and infestation spreads. Infiltrators are discovered. **Mid-campaign revelation** (see below).
4. **Counteroffensive:** captured technology pays off, and the player raids nests and alien bases.
5. **The Source:** an assault on the **seed-vessel buried beneath the Antarctic ice** (see §3.6). It is a point of no return, with a sacrifice.

### 3.4 Tone: full horror lean (decided)

**Intensity and touchstones**
- The tone aims at the intensity of *The Thing*, *Dead Space* and *Alien*.
- Visible body horror, paranoia, and harsh outcomes that stay with you.
- Expect a Mature (M) or PEGI 18 rating.

**The horror is systemic.** It should come out of mechanics and consequences, not only from gore effects:
- Implantation countdowns.
- Converted civilians you recognize from earlier missions.
- Infiltrators hiding inside your own roster.
- Soldiers coming home changed.

**Relief valves keep the game fun, not miserable**
- *Aliens*-style grunt banter and gallows humor that cracks under pressure.
- *Starship Troopers*-style propaganda newsreels between months, delivered as dark irony and built cheaply from text and stills.

**Accessibility still applies (§2)**
- A **reduced-gore** setting changes only the presentation: dismemberment, emergence scenes and corpse detail. Mechanics and story are unchanged.
- A content warning appears at first launch.

### 3.5 The revelation: human betrayal (decided)

**The secret.** **Meridian Consolidated** (placeholder) is the defense and aerospace contractor that builds much of Vigil's equipment and quietly bankrolls the Directorate. It made contact with the Concord **years before the invasion**. Since then it has traded human test subjects, sensor blind spots and political access for alien technology. The "accords" that defecting nations sign (§8.5) are brokered by Meridian.

**Act 1–2: foreshadowing the player can notice in hindsight**
- The Directorate's mission briefings come with **redacted** sections.
- Salvage contracts require some recovered specimens to be shipped "for analysis" to Meridian facilities. Those specimens never come back.
- Some abduction sites sit suspiciously near Meridian property.
- Meridian-built equipment is a little *too* good against certain aliens.
- A soldier who fought at a particular site files an unusual after-action report and is later reassigned out of Vigil. (They turn up again in Act 3.)

**Act 3: the reveal.** A captured Whisperer leader, or an infiltrator exposed inside Vigil, leads to a Meridian black site. In the reveal mission, humans and aliens are working side by side. Afterward the player makes a **strategic choice**:
- **Expose Meridian publicly.**
  - Global Confidence takes a sharp hit, and Meridian-aligned nations become hostile.
  - Vigil loses Meridian's funding and suppliers. Meridian-built gear can no longer be bought.
  - In return, accords become easier to break and defected nations easier to win back.
- **Use it quietly.**
  - Blackmail Meridian into keeping the money and gear flowing.
  - The Concord learns everything Meridian learns, so alien countermoves sharpen.
  - Late in the campaign Meridian betrays Vigil anyway, at the worst possible moment.

**Balancing the two paths (decided: different paths, both winnable).** Neither choice is "correct". Each produces a different campaign:

| | Expose publicly | Use it quietly |
|---|---|---|
| Short term | Harder: funding drops, Meridian gear and suppliers are lost, Meridian-aligned nations turn hostile | Easier: money and Meridian gear keep flowing |
| Mid and late game | Steadier: accords break more easily, nations are easier to win back, Meridian fights you in the open | Riskier over time: every Meridian leak sharpens alien countermoves, and a betrayal is guaranteed (the player doesn't know when) |
| What you're managing | A recovery from a hard hit | A tightrope of leaks and how far you trust Meridian |
| Ending influence | See §3.7 | See §3.7 |

Tuning target: in playtests, both paths should produce similar win rates on the same difficulty.

**After the reveal: Meridian becomes a full human enemy faction (decided).** Meridian's private forces, augmented with alien tech, become a full third faction in the mid and late game.

On the **"expose"** path, Meridian fights you openly from the reveal onward. On the **"use quietly"** path, the faction is used against the aliens until the betrayal, then turns on you.

- **Units** (placeholders):
  - **Security Troopers:** disciplined human soldiers who use cover and grenades like your own squad.
  - **Augments:** operatives with alien grafts and early psi implants. They mirror your Psi Operatives.
  - **Combat drones and hunter-killer robots.**
  - **Handlers:** Meridian officers who control captured, leashed aliens.
- **Tactical difference:** human enemies use the same morale and panic rules as your soldiers. They can be broken, they surrender, and they can be captured for interrogation, so fighting them is a different puzzle from fighting aliens.
- **Mission types:**
  - Black-site raids.
  - Rescuing abducted or "reassigned" soldiers.
  - Recovering stolen alien tech.
  - Stopping sabotage at your bases.
  - Exposing accords to win back nations that defected.
  - **Three-way fights** on some alien missions, where Meridian targets both sides and the player can exploit the chaos.
- **Strategy-layer presence:** Meridian actions appear on the globe next to alien countermoves: leaks, sabotage, buying off nations. Its activity is tied to the Bloom meter: Meridian feeds the Concord, so hurting Meridian slows the Bloom.

**Late-game texture (the ancient seed-machines).** The Antarctic vessel has been under the ice for a very long time. Meridian didn't *make* first contact; it *woke something up*.

### 3.6 Endgame: the seed-vessel under the ice (decided)

- **How the player finds it:** the trail of live captures (the original's capture gates) leads to the source. The Bloom on the globe visibly spreads outward from Antarctica, and interrogating a captured Hierarch confirms the location.
- **The final operation is a multi-stage descent**, with each stage its own mission:
  1. Take a surface staging area: an abandoned research station, in deliberate homage to *The Thing* (isolation, a whiteout storm, a paranoia event).
  2. Breach the ice shafts.
  3. Push through the vessel's living, mutated interior.
  4. Reach the core, where the Hierarchs and the Matron of Matrons wait.
- **Squad rules for the descent:** wounded soldiers can't be swapped out between stages, and fatigue carries over from one stage to the next.
- **Psi-implanted soldiers** are both the key and a liability inside the vessel (see §6.3).

### 3.7 Endings (decided: variants)

Every campaign ends with the same Antarctic descent (§3.6). The **epilogue** depends on three things:
1. **The Meridian path:**
   - **Exposed:** a public reckoning and an Earth that united around Vigil.
   - **Used quietly:** a victory built on secrets, with Meridian's fate depending on how the betrayal played out.
2. **How many nations you held or won back:** a united coalition, a fractured world, or Pyrrhic survival.
3. **Who survived:** which of your veterans, pilots and bonded pairs made it out.

**Presentation:**
- A propaganda **newsreel epilogue**, honest or spun depending on the path.
- A **memorial roll call** of everyone lost across the campaign.
- Short end cards for surviving veterans, built from their traits, scars and bonds.
- A defeat at the vessel gets its own bleak epilogue rather than a plain game-over screen.

---

## 4. Game structure

There are two layers, as in the original:

- **Command (strategic):** a real-time globe you can pause, plus your bases.
- **Field (tactical):** turn-based combat on a destructible map.

Everything that happens in the Field feeds Command. Score, funding, injuries, loot, captures, trauma and nation morale all flow from mission results.

```
Command (globe, real-time + pause)
 ├─ Detect → Intercept → Crash site / Landing / Terror / Nest / Base defense
 ├─ Research ⇄ Engineering (manufacture) ⇄ Economy (funding, sales, upkeep)
 ├─ Roster (recruit, train, heal, rest, bond, memorial)
 └─ Monthly Council Review (funding changes, defections, newsreel)
            │ mission launch          ▲ mission results
            ▼                         │
Field (turn-based tactical)  ──────────┘
```

### 4.1 Campaign opening (decided)

**1. Playable prologue: "First Response."**
- **Setup:** you command a squad of 4 regular-army soldiers sent to secure a "meteor" landing site at night. The mission is unwinnable, and that is the point.
- **What it teaches:** movement, Action Pips, cover, overwatch and the motion tracker. Each lesson is placed in the mission where it is needed, not in a separate tutorial.
- **What happens:** a Brood Drone moves faster than anything the soldiers have ever seen, and the tracker count keeps climbing. Extraction is the only objective that matters.
- **Afterward:** survivors (usually 1–2, sometimes none) carry over as Vigil's first soldiers, with a "First Response" decoration and an early trauma trait. The player's first emotional bond is formed by the game itself.

**2. Founding Vigil.** The player names the commander and chooses the **region for the first base**. Each region shapes early coverage (who you can reach fast) and grants a bonus. All bonuses below are placeholders to tune:

| Region | Bonus |
|---|---|
| North America | +funding from the start |
| Europe | Faster engineering |
| East Asia | Faster research |
| South Asia | Larger recruit pool; recruit quality rises sooner |
| Latin America | Faster fatigue and wound recovery |
| Africa | Cheaper base construction |
| Oceania | Wider sensor coverage |
| Russia / Central Asia | Interceptors with longer range and faster repair |

**3. Starting assets** (to be tuned):
- 1 base with an Access Lift, Barracks, Laboratory, Workshop, Hangar and a small Sensor Array.
- 1 dropship and 2 interceptors.
- About 8 recruits plus the prologue survivors.
- A small staff of scientists and engineers.
- Conventional weapons and armor.

---

## 5. Field: tactical combat

### 5.1 Action system: "Action Pips" (a hybrid)

**Problem:**
- Time Units are deep but opaque.
- Two actions per turn is readable but flat. It loses snap versus aimed shots, kneeling, saved reaction time, and cheap actions like opening doors.

**Proposal:** each soldier gets **4 Action Pips (AP)** per turn, shown as pips. Each movement band is drawn as a ring on the ground.

| Action | AP |
|---|---|
| Move (one band of about 4 tiles; rough terrain shortens the band) | 1 per band |
| Snap shot / Aimed shot / Burst | 1 / 2 / 2 |
| Throw or launch a grenade, use an item, reload | 1 |
| Kneel or stand, open a door, swap a hand item, pick up | free (1 per turn) |
| Overwatch | Reserve 1–2 AP. Each reserved pip pays for one reaction snap shot |
| Hunker / brace | 2 |

**Why this design:**
- It keeps the original's texture: snap versus aimed shots, and banking time for reaction fire.
- It has the readability of a small integer budget with visible rings.
- Firing does **not** end the turn automatically. The 4-pip budget limits shoot-and-scoot naturally.

**Status: adopted, pending the tactical prototype playtest** (see §14). The fallback is two Firaxis-style actions plus free micro-actions.

#### 5.1.1 How experience improves a soldier

Every soldier gets the same **4 pips**. Experience makes each pip *worth more*, so the budget stays readable and a veteran still feels far better than a rookie. Stats grow with use (§6.2); this table is what each stat buys inside a turn.

| Stat | What it changes in a turn | Rookie → veteran (approximate, to be tuned) |
|---|---|---|
| **Mobility** | Tiles per movement band, so the rings visibly get bigger | 4 → 6 tiles per pip |
| **Aim** | Base hit chance for every shot mode | ~55% → ~90% base |
| **Reactions** | Who wins an interrupt when an enemy moves into view (the original's initiative contest), and the aim penalty on reaction shots | Rookies are often beaten to the shot; veterans usually fire first, with a smaller penalty |
| **Strength** | Weight carried before encumbrance shrinks the movement bands; throwing range | Light kit only → heavy weapon plus a full belt |
| **Throwing** | Grenade accuracy and how far grenades scatter | Wide scatter → near-pinpoint |
| **Health** | Hit points and the bleed-out window | — |
| **Resolve** | Morale loss taken, panic chance, resistance to psionics | Breaks at the first horror → steady under mind-control attempts |

Rank abilities layer pip-economy perks on top of these stats. A few examples:

- **Quick Hands:** one free reload per turn.
- **Steady Aim:** a Marksman's aimed shot costs 1 pip.
- **Veteran's Tempo:** once per mission, +1 pip for one turn.
- **Hair Trigger:** an overwatch pip can fire an aimed shot instead of a snap shot.

Three guardrails keep veterans precious without making rookies useless:

- Stats have **caps** with diminishing returns.
- **Fatigue and trauma** (§6.4) stop you fielding the same A-team every mission.
- The **4-pip ceiling** never grows permanently. Only temporary boosts go above it.

### 5.2 Cover, sight and fog of war

- **Cover:**
  - Half and full cover are shown with shields on each tile, as in Firaxis XCOM.
  - **Cover is physical.** It is a property of tile parts with hit points, so destroying a wall removes the cover it gave.
- **Flanking and elevation:**
  - Flanking removes the target's cover.
  - High ground adds aim. Falling from a height deals damage.
- **Vision:**
  - Daylight vision is about 20 tiles. At night, vision is limited to light sources: flashlights (cones), flares, fires and muzzle flashes.
  - Some aliens see in the dark, which forces researched countermeasures (night-vision optics, thermal sensors).
- **Fog of war** has three states: unexplored, remembered, visible.
- **Motion tracker** (signature mechanic):
  - Every squad carries a tracker that shows **movement blips** beyond sight, at a limited range.
  - Blips show motion, not identity. A blip could be a civilian, an alien, or a door swinging in the wind.
  - The audio ping speeds up as the nearest blip gets closer.
  - Upgrades: thermal (sees stationary living targets) and seismic (sees burrowers).
  - Some aliens are invisible to particular sensor types.

### 5.3 Enemy awareness (instead of Firaxis "pods")

The aliens are simulated, not scripted to wait.

**Aliens see the way soldiers do.** They use the same line-of-sight calculation as your squad, through the same windows, doorways and holes you blast. Each species has its own senses:

- **Vision range and lighting:** some species see only by light, like humans. Others see in the dark, so darkness protects you from some aliens and not others.
- **Thermal sight:** sees through smoke and spots warm bodies even when they stand still. Shrouds have it.
- **Hearing:** some species are nearly blind but hear well. They react to noise radius and footsteps.
- **Psionic sense:** late-game species detect **psi-implanted soldiers** through walls, and from farther away the stronger the implant.
- **Shared sight:** Whisperers share vision with each other, but only with other Whisperers in range.

An alien knows **only what it has personally seen, heard or been told** by a linked ally. It remembers your last known position and searches from there. The AI never reads the true map state (see the Tactical AI contract in §10.3). Its senses are recorded in the encyclopedia once researched.

For readability:
- When you can see an alien and know its species, the **tiles it can see are shown**: a sight cone tinted by its sense type.
- Tiles where your soldier would be **heard** at the noise of their next action are marked as well.

Each alien moves through awareness states:

- **Unaware:** patrolling or performing its mission task.
- **Suspicious:** heard noise, saw a light or a body. It investigates.
- **Hunting:** knows roughly where you are. It coordinates and flanks.
- **Engaged:** in combat.

Rules:
- **There is no free "scamper" move** when an alien is revealed.
- **Noise is a resource.** Each weapon has a noise radius. Suppressed weapons, melee and stun are quiet. Explosives are loud and bring aliens toward you (borrowed from the Lost in *War of the Chosen* and from *A Quiet Place*).
- **The squad starts concealed** on most missions (from XCOM 2). The detection radius is shown in red, and you choose when to spring the ambush.

### 5.4 To-hit and damage

- **Shown odds are the real odds.** Hover a shot to see the modifier breakdown: skill, weapon, range, cover, elevation, wounds, stance, visibility.
- **Damage:**
  - Damage is rolled within a range, so outcomes are graded rather than all-or-nothing.
  - **Grazes** do partial damage on near-misses.
  - **Armor** reduces damage, and some weapons shred it.
- **Missed shots are physical projectiles.** They continue along their path and can hit terrain, civilians, explosive barrels or squadmates. Friendly-fire risk is shown in the shot preview.
- **Optional "Steady Hands" setting** (named and disclosed, never hidden): after consecutive misses, the soldier's next shot gets a visible bonus that is displayed as part of the odds.

### 5.5 Destruction and environment

- **Map model:** a voxel-lite tile model like the original's. Each tile has up to 4 parts: floor, west wall, north wall, object. Each part has armor, hit points, flammability and a "destroyed variant".
- **Explosions and collapse:**
  - Explosions apply blast falloff to units and terrain.
  - When supports are destroyed, structures **collapse**. Floors with nothing beneath them fall, carrying units and debris with them.
- **Hazards:**
  - **Fire** spreads through flammable parts. **Smoke** blocks sight.
  - **Acid** comes from certain alien blood and attacks. It eats through armor, floors and cover over several turns.
  - **Alien growth (Bloom):** creep terrain that blocks movement, hides burrowers and slowly spreads.
- **Breaching:** shaped charges, breaching rounds and heavy weapons let you make your own doorways.

### 5.6 Procedural maps

- **Generation method:** parcels are authored by hand, and the layout is procedural ("plot and parcel", as the original and XCOM 2 both do).
  - **Biome:** pick a biome tileset, such as farmland, suburb, dense urban, arctic station, jungle, desert, industrial port, research facility, alien nest, or alien-converted terrain.
  - **Mission set pieces:** place the mission's set pieces, such as a crashed craft (with damage variants), a landing zone, a hive core or a terror epicenter.
  - **Fill and connect:** fill the remaining space with parcels and connect them with roads and paths.
  - **Lighting:** apply time of day, weather and lighting from the Command layer's real globe position.
- **Multi-level maps:** 3–4 floors on most maps, with rooftops, basements and multi-deck alien craft.
- **Base defense maps** are generated from **your actual base layout** (from the original).
- **Crash sites** depend on how the craft came down. A heavily damaged UFO means fewer surviving aliens and a broken hull, but also less salvage, so interception choices feed into the tactical map.

### 5.7 Deployment, extraction and pressure

- **The dropship is a lifeline and a character.** It has a named pilot, upgrades, a ramp choke point at the start and an extraction zone.
- **Dropship support (decided: limited).** Once per mission, then on a cooldown after upgrades, the squad can call one of these:
  - **Flare drop:** lights a large area at night.
  - **Supply drop:** ammo, medkits, or a replacement grenade belt.
  - **Gun run:** strafes a marked line. It wrecks terrain, risks civilians and squadmates, and is shown in the preview like any explosive.
  - **Anti-air aliens** can drive the dropship off or damage it. A damaged dropship may need a new landing zone or a longer extraction wait. Killing the anti-air unit is often a mission's real priority.
  - Late in the campaign, an alternative insertion opens up: **orbital drop pods**. Pods are fast and land the squad scattered.
- **Evac is available at any point.** Partial success is a real outcome.
- **Soft pressure instead of hard turn limits.** Each mission picks one or two of these:
  - Alien reinforcements that escalate over time.
  - Civilians being cocooned or converted as the turns pass.
  - Infestation spreading.
  - The dropship's fuel or air cover running out.
  - Salvage that a crashed craft's self-destruct will destroy.
- **A hard timer only when the fiction demands one,** such as a reactor overloading. The option to disable hard timers is always available.
- **No last-alien hunts.** Once the objective is complete, surviving aliens either flee or become *tracked* on the tracker. The player can choose to extract immediately or hunt for bonus salvage.

---

## 6. Soldiers

### 6.1 Identity

- **Profile:** name, callsign, nationality, voice set, appearance and a **personality trait** (for example: Joker, Stoic, Zealot, Veteran, Greenhorn, Cynic). The trait drives procedural barks and how bonds form.
- **Character pool:** import friends and save squads to share.
- **Memorial wall:** cause of death, kills, missions, and the squadmates who were present. Optional epitaphs.
- **Service record and decorations:** medals for specific deeds.

### 6.2 Growth: a hybrid of the original and the remakes

- **Stats grow with use,** as in the original. Hitting shots improves Aim. Taking reaction shots improves Reactions. Surviving panic checks improves Resolve.
- **Ranks unlock class abilities** as in Firaxis: one choice from two per rank, with cross-class options through training.
- **Stats:**
  - Health, Aim, Reactions, Mobility, Strength (carrying capacity), Throwing.
  - **Resolve** (bravery and morale resistance).
  - **Psi Compatibility** (hidden until a research scan reveals it; decides whether a soldier can safely take a psi implant, §6.3).

### 6.3 Classes (placeholder names)

| Class | Role | Signature tools and abilities |
|---|---|---|
| **Rifleman** | Line infantry, flexible | Burst fire, suppression, field promotion |
| **Breacher** | Close-quarters assault | Shotgun, breaching charges, door-kick, run-and-gun |
| **Gunner** | Heavy weapons | Machine gun, rockets, shred armor, area denial |
| **Marksman** | Overwatch at long range | Rifle that can use a squadmate's sight line, called shots at limbs and weak points |
| **Corpsman** | Medic and morale | Stabilize, triage, combat stims, calm (reduces panic) |
| **Technician** | Gear specialist | **Sentry guns** (with ammo counters), drones, hacking, tracker upgrades |
| **Psi Operative** (late) | Psionic | Created by **surgically implanting alien psi tissue**, not by innate talent (see below) |

Body augmentation comes from research and is an **irreversible** choice that changes the soldier. Each soldier gets **one augment path**: gene therapy, cybernetics, *or* a psi implant (D32, RESEARCH §4.3). Powered frames are armor, not augments.

#### 6.3.1 Psionics through alien implants (decided)

Humans have no natural psionic powers. Psionics is **alien technology**: tissue cultured from captured Hierarchs and Whisperer leaders is grafted into a volunteer's brainstem.

- **How it unlocks:**
  1. Capture the right aliens.
  2. Research the implant.
  3. Scan soldiers to reveal their Psi Compatibility.
  4. Perform surgery at the Medical Bay. This replaces the original game's Psi Lab.
- **The procedure is permanent.** The soldier changes class to Psi Operative and keeps their stats.
- **Risks** (the "interface cost", §8.4):
  - **Rejection:** soldiers with low compatibility can suffer trauma, lose stats, or die on the operating table. The odds are shown before you commit.
  - **Being heard:** aliens with a psionic sense detect an implanted soldier at a greater range (§5.3). The power makes them easier to find.
  - **Bleed-through:** implanted soldiers sometimes receive alien visions. These are intel events that reveal Concord plans, with a small trauma risk each time.
- **Abilities** (placeholders): Dampen (shields nearby allies from panic and mind control), Read (reveals the awareness state of nearby aliens), Lash (psionic stun, good for captures), and, later, Dominate (mind control, with a chance of backlash).
- **The endgame twist:** inside the seed-vessel (§3.6), the Hierarchs can reach *through* the implants. Implanted soldiers are both the only way to open the vessel's psionic locks and the soldiers most at risk of being turned.

### 6.4 Fatigue, wounds, morale and trauma

- **Wounds:**
  - Damage can cause a **bleeding wound**, which costs HP every turn until it is treated.
  - **Critical wounds** cause lasting injuries until surgery: a limp, tremor or lost eye, each with a stat penalty.
  - Recovery time scales with severity.
- **Fatigue:** every mission adds fatigue. Tired soldiers have reduced Resolve, and **exhausted** soldiers cannot deploy. This forces you to rotate a larger roster.
- **Morale during a mission:**
  - **Morale drops** when squadmates die, when the soldier is hit, when an ally is mind-controlled or converted, and when horrors are seen for the first time.
  - **Morale recovers** with kills, an officer present, a bonded squadmate nearby, and a Corpsman's Calm.
  - **At zero morale** the soldier panics: freezes, flees, or fires blindly (Berserk).
- **Trauma after a mission** (from *War of the Chosen*, deepened):
  - A soldier who panicked or watched a bonded partner die may gain a **trauma trait**, for example *Phobia: [specific alien]*, *Shellshock*, *Survivor's Guilt*, *Hypervigilant* or *Insomnia*.
  - Traits are treated with therapy time in the Infirmary.
  - **Some veterans earn positive scars** instead: *Hardened*, *Vengeful*, *Steady*.

### 6.5 Squad size and roster (decided)

**Squad size on a mission grows from 4 to 8:**
- **4 at the start.** Easy to learn, and every soldier matters.
- **6** after the first dropship cabin upgrade (Engineering).
- **8** after the second upgrade, which needs alien-derived materials.
- Drones and robots take squad slots, so bringing them is a real trade-off (see §6.6).
- Mission generation scales the number of aliens and the map's size to the squad size you deploy.

**The roster (soldiers on the books) aims for about 15–30:**
- **Capacity:** each Barracks module holds about 10 soldiers.
- **Why that size:**
  - Big enough that fatigue, wounds, trauma and implant recovery force you to rotate soldiers.
  - Small enough that you know most of your soldiers by name.
- **Recruiting:** soldiers come from a monthly recruit pool. Pool size and recruit quality improve with the Confidence of the regions that supply them.
- **Infiltration risk:** once Veneers appear, a recruit might be an infiltrator (§7). Recruiting fast and recruiting safely pull against each other.

### 6.6 Vehicles (decided: drones and tracked robots at launch)

| Vehicle | Squad slots | Role | Rules |
|---|---|---|---|
| **Recon drone** (early) | 1 | Scouting and spotting | Flies, fragile, quiet. Extends the motion tracker's range. Can deploy one sentry gun or mark targets. Cannot pick up items |
| **Medical / support drone** (mid) | 1 | Healing and resupply | Stabilizes and heals at range, carries ammo |
| **Tracked combat robot** (mid; heavy variant late) | 2 | Mobile cover and heavy weapons, the original's "tank" role | No morale, immune to panic and mind control. Blocks a corridor. Can't be healed in the field; **repaired at base** for credits and engineer time. Too big for narrow interiors. Destroyed robots leave salvageable wrecks |

- **Upgrades:** vehicles take weapon and module upgrades from the same research tree as soldiers' gear.
- **Psychology:** vehicles have no personality, but they get a name and a service record. Soldiers' barks mention them, and losing a long-serving robot is meant to sting a little.
- **Stretch goal:** pilotable mech frames. They would need maps with wider interiors and a dedicated balance pass.

### 6.7 Bonds

- Soldiers who serve together build rapport. Compatible personalities bond faster.
- **Bond benefits:** shared reaction fire, bonus aim and morale when adjacent, and a "Stand With Me" action that cleanses panic.
- **Losing a bonded partner** is a major trauma event.
- Rivalries are possible as well (stretch goal).

---

## 7. Aliens (placeholder roster)

> **The full roster and ecology are in [ALIENS.md](ALIENS.md).** That doc covers biology, senses, ranks, abilities, weaknesses, research and capture gates, escalation by act, and encounter rules. This section is a summary.

Each species is designed from its ecology: role in the hive, reproduction, and how it hunts. The original game's roster structure informs this list. No original names or designs are reused.

| Unit | Role | Signature mechanics | Moral-distress hook |
|---|---|---|---|
| **Whisperers** | Small psionic scouts and controllers | Fragile, sees through each other's eyes. Leader ranks use **panic** and **mind control** | Your own soldier turns their gun on the squad |
| **Drifters** | Hovering skirmishers | Fly, take high ground, weak armor | — |
| **Bulwarks** | Heavy shock troops | High HP, plated armor, charge attacks | — |
| **Veneers** | Human-passing infiltrators | Hide among civilians and within human proxy forces. Detected by scanners | Any civilian might be one, so who do you shoot? |
| **Brood** (lifecycle) | The infestation line | **Seeder** latches on and implants. **Implanted** victims incubate over days. A **Drone** hatches, and nests are tended by a **Matron** | A soldier comes home implanted (see below) |
| **Husks** | Converted humans | Slow, numerous. Kills on Husks refund pips (a headshot rule borrowed from the Lost) | They were civilians. Some can still be saved with a researched cure |
| **Shrouds** | Cloaked stalkers | Thermal vision, invisible to optical sight, drag soldiers away | Soldiers go missing mid-mission. Can you get them back in time? |
| **Discs / Striders / Lancers** | Grown war machines | Hover disc that explodes when destroyed; heavy walker; rooted anti-air artillery that threatens the dropship. Vulnerable to EMP | — |
| **Hierarchs** | The ruling caste | Strong psionics, rarely on the field. Capturing one is a major goal | — |

**Implantation (the signature moral-distress mechanic):**
- A soldier hit by a Seeder becomes **Implanted**. The player sees an incubation countdown measured in days.
- **Extraction options:**
  - Evacuate in time and spend expensive surgery at a Medical Bay. The soldier is out for weeks and may come back with trauma.
  - If no surgery is available, choose to quarantine the soldier or take a mercy option.
- **Leaving an implanted soldier behind** produces a Drone that later appears in an infested region.
- **Incubation is visible.** As the countdown runs, the soldier's portrait, barks and biomonitor trace change. Late stages cause stat penalties and panic in the soldier's squadmates.
- **If the countdown runs out**, whether in the barracks or on a mission, the emergence is a *scene*. On a mission it spawns a Drone next to the squad. In the barracks it triggers an emergency containment event at the base.

**Paranoia: infiltration of your own roster** (a nod to *The Thing*):
- Once Veneers appear, **some new recruits, rescued soldiers and returning captives may be infiltrators.**
- **Screening:** research unlocks screening, but scans are slow and expensive. Screening everyone strains your budget and Medical Bay capacity.
- **Undetected infiltrators** can reveal themselves mid-mission at the worst moment, sabotage the base, or leak intel that sharpens alien countermoves.
- **A set-piece event** forces a tense screening of the whole barracks at once. It plays out as a sequence of reveals.
- **Fairness rule:** signs are always present for a player who pays attention, so infiltration is never a coin flip. Examples: odd barks, a biomonitor trace slightly off, and stats that never change with use.

Other mechanics that echo the Chryssalid cascade: **cocooned civilians** on maps can be cut free during the mission. Wait too long and they become Husks.

**The source is always killable:**
- Mind control ends when the controller dies.
- Conversion stops when the nest's Matron dies.
- This keeps distress fair (a lesson from the Firaxis games).

---

## 8. Command: strategic layer

### 8.1 Globe and time

- **Globe:** a 3D globe running in real time with pause and several speeds. A day/night line moves across it, and that line sets the lighting for each mission.
- **Regions:** about 12 member nations or blocs, each with **Confidence** (0–100) and a funding contribution.
- **Infested zones:** spread visibly across the globe, recolored by the Bloom (a nod to the red weed in *War of the Worlds*).
- **Coverage overlays:** radar and sensor coverage are shown on the globe, with a preview before you build.

### 8.2 Detection and interception

- **Detection:**
  - Sensor networks are ground radar and later orbital sensors, plus a late upgrade that decodes alien signals (like the original's Hyper-Wave).
  - **Better sensors reveal more information, not only more range:** craft type, crew species, mission type, destination.
- **Interceptors:** stationed at bases, with fuel range, damage and repair time.
  - **Hardpoints (decided):** each craft has weapon and module hardpoints. Weapon hardpoints take missiles, cannons, lasers and the like. Module hardpoints take armor plating, fuel tanks, ECM, or a sensor pod that reveals UFO details sooner.
  - **Named pilots (decided):** every craft has a pilot with a callsign, a portrait and a voice set.
    - Pilots gain experience: better evasion, faster reactions in the range-band fight, and perks such as "steady lock" and "ace".
    - Pilots get fatigued and wounded. When a craft goes down, a pilot can eject and be killed, captured, or rescued in a recovery mission.
    - Dead pilots go on the memorial wall.
- **Air combat (decided: range-band minigame):**
  - A short real-time-with-pause engagement, usually under 60 seconds.
  - **Range bands:** close, medium and long. Each weapon has an effective band.
  - **Commands:** close in, hold range, break off, or use a consumable (countermeasure, afterburner, target lock).
  - **Wingmen:** two or three interceptors can engage together.
  - **Damage choice:** downing a UFO gently means more salvage and more survivors on the crash site. Shooting hard means fewer aliens and less loot.
  - **Auto-resolve**, with predicted odds, for any engagement.
- **Interceptor progression:** better craft come from reverse-engineering alien propulsion and hull alloys, over 3–4 craft tiers.

### 8.3 Bases

- **Layout:** a top-down grid of about 6×6 per base, from the original. It offers more freedom than the Firaxis ant farm and provides the layout for base-defense maps.
- **Adjacency bonuses** (from Firaxis): labs next to labs, workshops next to workshops, and generators powering their neighbors.
- **Power** is a constraint.
- **Multiple bases:** build more bases for coverage and specialization. More bases means more upkeep and more targets for alien retaliation.
- **Facilities** (placeholders): Hangar, Barracks, Laboratory, Workshop, Medical Bay (healing, surgery, therapy, psi implants), Containment (live captures), Sensor Array, Generator, Training Range, Defense Battery, and later shields.
- **Base defense:** a full tactical mission fought on your base.
  - Defense batteries weaken the attackers before they land.
  - Sentry guns, barricades and a last stand at the hangar (borrowed from *Aliens*).
  - Losing the base loses the craft and staff stationed there.

### 8.4 Research and engineering

> **The full tech tree is in [RESEARCH.md](RESEARCH.md):** tracks, tiers, gates, materials, interface costs and pacing by act.

- **Staff:** scientists and engineers, with Labs and Workshops limiting capacity.
- **Tree shape:** conventional weapons, then **laser**-class, then **plasma**-class, then late exotic weapons. Armor goes from ballistic vests to composite plate, powered frames and late-game flight or cloaking suits. Medical research covers trauma kits, surgery, implant extraction, Husk reversal, stims and therapy. Vehicles: drones, then tracked robots and their heavy variant (§6.6). Mech frames are a stretch goal.
- **Hard gates:**
  - Recovered artifacts are required for breakthroughs, so you need to capture weapons and power sources.
  - **Live captures are required for story progression** (from the original). Specific ranks unlock decoders, nest locations and the endgame.
  - This makes stun weapons and capture tactics central.
- **Interface cost** (from *District 9*): some alien tech requires genetically tuned operators or carries risks such as instability, contamination or psionic exposure. Using it should feel like a bargain.
- **Engineering:** individual items are manufactured (from the original), but with persistent loadouts and auto-restock so there is no busywork. Gear upgrades from research can automatically re-fit equipped weapons, the Firaxis approach.
- **Salvage economy:** alien materials can be sold. To stop the original's manufacture-to-sell exploit, **market prices drop as you sell more** of any item and recover over time.

### 8.5 Funding and Council Review

- **Monthly Council Review:** funding from each nation changes based on regional performance. The formula is shown to the player openly (adapted from the original):
  - Missions answered or ignored in that region.
  - Civilian and soldier losses.
  - UFOs downed.
  - Infestation level.
- **Confidence and defection:**
  - **Low Confidence** cuts funding.
  - At **zero**, a nation may **defect**: it signs an accord with the aliens and becomes hostile, with infiltrator activity and proxy missions. Defected nations can be **won back** by clearing their nests and exposing the accord (a comeback path).
- **The choose-one-of-three dilemma** (from Firaxis): simultaneous incidents force you to pick a single site to answer, so other regions lose Confidence.
- **Propaganda newsreel:** a short in-world broadcast that spins the month's events.
- **Loss conditions:**
  - Too many nations defect.
  - Global Confidence collapses for 2 consecutive reviews.
  - All bases are lost.
  - The Bloom reaches the conversion threshold.

### 8.6 Alien escalation: one visible clock

- **The Bloom meter.** Instead of several overlapping clocks (a lesson from Firaxis's own criticism of its games), there is **one** global meter: how close Earth is to conversion.
- **What pushes it up:** nests spreading, successful harvests, defected nations.
- **What pushes it down:** destroying nests and alien bases, and story missions.
- **Escalation scales with the player** as well as the calendar. It reacts to the player's tech level and roster strength, which protects against both late-game trivialization and early death spirals.
- **Alien countermoves:** at intervals, the Concord takes a named strategic action shown on the globe, similar to Dark Events but announced when your intel is good enough. Examples:
  - Retaliation against a base.
  - Infiltrating a nation.
  - New bioforms deployed.
  - A sensor blackout.

---

## 9. Aesthetic direction

- **Visual style:** stylized low-poly 3D in a "used-future industrial" look.
  - Chunky silhouettes, hazard stripes, stencils, decals.
  - Strong, simple materials. Lighting carries the mood.
- **Palette:**
  - Human side: olive drab, gunmetal, sodium orange, warning yellow.
  - Alien side: wet black, matte cyan and violet markings, iridescence. Aliens do not glow (see ART_DIRECTION.md).
  - The two sides never share a color, so the player can read the battlefield instantly.
- **Creatures:** silhouette first (an *Attack the Block* lesson). Animation, silhouette and sound carry the horror, not polygon count.
- **Diegetic UI:**
  - Green-phosphor CRT, scanlines and blocky vector graphics, laid out like a tactical console.
  - A **motion-tracker widget** and a **biomonitor strip** for each soldier, with heart-rate traces that spike under stress.
  - A helmet-cam view during shots.
  - The Command layer looks like a war-room console.
- **Camera:** isometric-ish, rotating in 90° steps, with free zoom. Short action cams can be turned off.
- **Audio:**
  - Mechanical rifle chatter and the **accelerating tracker ping**, the signature sound.
  - Radio-filtered barks: compressed, squelched, and cheap to localize.
  - Alien clicks, infrasound and mimicked human voices.
- **Music:**
  - Low drones and percussion on the tactical layer, snare for briefings, synth on the strategic layer.
  - Silence used on purpose.

---

## 10. Technical direction

### 10.1 Target hardware and budgets

- **Reference machine:** Apple M3 MacBook Air or Pro, 8 GB unified memory, integrated GPU, Retina display. It must run very smoothly here.

| Metric | Budget |
|---|---|
| Frame rate (tactical, 1080p-equivalent render scale) | 60 fps sustained; never below 45 in the heaviest explosion or fire turn |
| Memory | ≤ 2 GB resident |
| Install size | ≤ 3 GB |
| Load times | Mission load ≤ 5 s; save/load ≤ 2 s |
| AI turn duration | ≤ 3 s of thinking per alien turn, with an option to skip alien moves you can't see |

- **Platforms:** macOS and Windows are both **first-class launch platforms**, built and tested from the same project. Linux comes with them almost for free from Godot. Steam Deck is a stretch goal.

### 10.2 Engine recommendation

**Recommended: Godot 4.**

- **Why:**
  - Free and MIT-licensed, with no runtime fees.
  - Lightweight editor and runtime, and runs well on an 8 GB M3.
  - Good 2.5D and 3D support for low-poly art.
  - Exports to Mac, Windows and Linux.
  - Data-driven resources make modding feasible.
- **Alternatives considered:**
  - *Unity*: mature, but the licensing history and editor weight count against it.
  - *Bevy* (Rust): fast and ECS-native, but an immature editor slows down content work.
  - *Custom C++/SDL2*: maximum control, but a big effort just to build the engine.

### 10.3 Architecture: subsystems and their contracts

The tactical simulation is **deterministic and separate from presentation**. That enables replays, rewind, testing and fast AI turns.

| Subsystem | Reads | Writes | Does NOT touch |
|---|---|---|---|
| **Campaign Sim** (Command) | Campaign state, data tables, mission results | Campaign state (time, funds, nations, Bloom, research, roster) | Tactical map state; rendering |
| **Mission Generator** | Mission request (type, biome, time of day, crash damage, base layout), parcel library | A self-contained mission definition (map seed, parcels, spawns, objectives) | Campaign state (it receives a request; it never mutates the campaign) |
| **Tactical Sim** | Mission definition, squad snapshot | Tactical state; event log; a mission-result record when the mission ends | Campaign state; rendering; input devices |
| **Tactical AI** | A *perception-filtered* view of tactical state (what each alien has seen or heard) | Action commands submitted to the Tactical Sim | Ground-truth state it shouldn't know (no cheating); rendering |
| **Presentation** (rendering, audio, UI) | Tactical or Campaign state (read-only) and the event stream | Player intents (commands) only | Game state directly; it never mutates the sim |
| **Persistence** | Campaign and tactical state | Save files (versioned, human-readable data) | Gameplay logic |
| **Data/Mod Layer** | Data files (units, weapons, research, parcels) | Loaded, validated definitions | Runtime state |

- **Cross-platform rule:** no platform-specific code in gameplay. Anything that differs by platform (file paths, window and display handling, input glyphs) lives in a thin platform layer under Presentation and Persistence.

### 10.4 Distribution, installation and running

Goal: **download, double-click, play** on both Mac and PC. No installers to configure, no runtimes to install, no command line.

| | macOS | Windows |
|---|---|---|
| **Build** | One "Universal" `.app` that runs natively on Apple Silicon and Intel | A single `.exe` with the game data embedded, 64-bit |
| **Package** | `.dmg` (drag to Applications) or `.zip` | `.zip` (unzip and run); an optional installer later |
| **Trust prompts** | Code-signed with an Apple Developer ID and **notarized**, so macOS opens it without "unidentified developer" warnings | Code-signed, so Windows SmartScreen doesn't show its "unknown publisher" warning |
| **Graphics** | Godot's native Metal backend on Apple Silicon (verify the version during the prototype) | Vulkan or Direct3D 12, with Godot's OpenGL "Compatibility" renderer as a fallback for old GPUs |
| **Saves and settings** | `~/Library/Application Support/DeepVigil/` | `%APPDATA%\DeepVigil\` |

- **Saves work on both platforms.** A campaign saved on a Mac loads on a PC, and the reverse.
- **Cloud saves** come through Steam Cloud if we ship on Steam.
- **Storefronts:** Steam is the best fit, since it handles install, updates and cloud saves on both platforms. itch.io works too, with or without its app. A direct download from GitHub Releases works for testers.
- **Automated builds:** a GitHub Actions workflow exports Mac and Windows builds on every tagged version, so both platforms are always built from the same commit. Mac signing and notarization run in that pipeline.
- **Costs to plan for:**
  - Apple Developer Program membership, needed to notarize.
  - A Windows code-signing certificate or signing service.
  - Until we have both, testers will need to approve the app once by hand: right-click → Open on Mac, "More info → Run anyway" on Windows.
- **First launch:**
  - Detect the GPU and pick a quality preset automatically.
  - Run in a window at the display's native scale, with fullscreen one keypress away.
  - No launcher, and no account required.

- **Determinism:** the tactical sim uses a seeded RNG stored in the save, plus a command log. Rewind replays the log up to N−1. Rewinding cannot be used to re-roll an outcome unless an explicit option allows it.
- **Data-driven content:** all units, weapons, research, facilities and parcels are defined in data files from day one. That supports balancing, modding and translation.

---

## 11. Development phases (by scope, not dates)

1. **Tactical prototype:** gray-box map, one biome, 4 soldiers against 2 alien types. Covers Action Pips, cover, line of sight and fog of war, overwatch, destruction and fire, motion tracker, alert-state AI. **Exit criterion:** the core loop is fun with placeholder art.
2. **Tactical vertical slice:** procedural parcel generation (2 biomes), 4 classes, morale and panic, wounds, crash-site mission, concealment, evac. First art-style and audio pass.
3. **Command layer:** globe, detection, interception, one base, research and engineering, monthly review, mission results feeding back into the campaign.
4. **Soldier life:** fatigue, trauma, bonds, memorial wall, barks, character pool.
5. **Content and escalation:** full alien roster and lifecycle, Bloom spread, nests, terror and base defense, defection, the story spine and acts.
6. **Polish and accessibility pass:** full accessibility settings, balance, performance against the M3 budget, localization prep, modding documentation.

---

## 12. Feature inheritance summary

| Feature | From the 1994 original | From Firaxis XCOM / XCOM 2 | New or changed in *Deep Vigil* |
|---|---|---|---|
| Actions | Time Units (deep) | Two actions (readable) | 4 Action Pips with rings |
| Shot odds | Visible, harsh | Visible but secretly fudged | Real odds, optional disclosed luck smoothing |
| Missed shots | Physical projectiles | Abstract | Physical projectiles, previewed |
| Destruction | Full tile destruction | Cover destruction | Tile parts with collapse, acid and alien growth |
| Maps | Procedural blocks | Plot and parcel | Parcels and set pieces, lighting from the globe |
| Enemy reveal | Simulated AI | Pods with a free scamper move | Alert-state AI, noise, concealment |
| Time pressure | None | Hard timers | Soft pressure; hard timers only when the story calls for it, and they can be turned off |
| Last alien | Tedious hunt | n/a | Aliens flee or appear on the tracker after the objective |
| Soldier growth | Stats grow with use | Class skill trees | Both |
| Soldier psychology | Morale and panic | Will, traits, bonds, fatigue | All of these, plus positive scars |
| Strategic map | Globe, 16 nations, score | Council panic, doom clock | Globe, Confidence and defection, a single Bloom clock |
| Air combat | Stance duel | Minigame (stat check) | Range bands, wingmen, damage-versus-salvage choice, auto-resolve |
| Base | Grid with defense map | Ant farm with adjacency | Grid with adjacency and power, defense map |
| Economy | Selling exploit | No item manufacturing | Manufacturing, auto-restock, prices that saturate |
| Captures | Required for story | Interrogation | Required for story, plus interface costs |

---

## 13. Open questions for review

1. ~~**Action system**~~: decided, 4 Action Pips (see §14).
2. ~~**Squad size**~~: decided, 4 growing to 8, with a roster of about 15–30 (see §6.5).
3. ~~**Campaign start**~~: decided, a playable prologue, then a single base in a region you choose (see §4.1).
4. ~~**Mid-campaign revelation**~~: decided, human betrayal by Meridian (see §3.5).
5. ~~**Tone**~~: decided, a full horror lean (see §3.4).
6. ~~**Psionics**~~: decided, alien implants (see §6.3.1).
7. ~~**Ground vehicles and mechs**~~: decided, drones and tracked robots at launch, mechs as a stretch goal (see §6.6).
8. ~~**Air combat depth**~~: decided, the range-band minigame with hardpoints and named pilots (see §8.2).
9. ~~**Engine**~~: decided, Godot 4, with Mac and PC as first-class platforms (see §14).
10. ~~**Name and identity**~~: decided. Title *Deep Vigil*, force *Vigil* (D23). Insignia, ranks, slang and motto are in [IDENTITY.md](IDENTITY.md) (D35–D38). Run a formal trademark check before release. Never use "Space Marine" as an in-game unit or faction name: Games Workshop's registration covers games.
11. ~~**Repository licensing**~~: decided, docs under CC BY-NC 4.0, everything else all rights reserved (see `LICENSE.md`).
12. ~~**Meridian choice balance**~~: decided, different paths that are both winnable (see §3.5).
13. ~~**Meridian human faction**~~: decided, a full faction in the mid and late game (see §3.5).

---

## 14. Decisions log

| # | Decision | Date | Notes |
|---|---|---|---|
| D1 | **4 Action Pips** per soldier; experience makes each pip worth more but never adds permanent pips (§5.1, §5.1.1) | 2026-12-11 | Confirm in the tactical prototype; the fallback is two actions |
| D2 | **Honest odds:** the hit chance shown is the real chance; missed shots are physical; luck smoothing is an optional, named setting | 2026-12-11 | |
| D3 | **Simulated alien awareness:** shared line-of-sight rules, per-species senses, AI limited to what it perceives, no pod scamper (§5.3) | 2026-12-11 | |
| D4 | **Soft mission pressure, no last-alien hunts** (§5.7) | 2026-12-11 | |
| D5 | **Implantation** is the signature moral-distress mechanic (§7) | 2026-12-11 | |
| D6 | **One doom clock (the Bloom)**, plus defection and win-back for nations (§8.5, §8.6) | 2026-12-11 | |
| D7 | **Godot 4**, with macOS and Windows as first-class platforms and download-and-play distribution (§10.2, §10.4) | 2026-12-11 | |
| D8 | **Mid-campaign revelation:** Meridian, a defense contractor, has secretly traded with the Concord; the player chooses to expose it or use it quietly; Meridian forces become a human enemy faction (§3.5) | 2026-12-11 | Ancient seed-machines kept as late-game texture |
| D9 | **Full horror lean**, with systemic horror, humor as relief, and a reduced-gore option that changes presentation only (§3.4) | 2026-12-11 | Expect an M / PEGI 18 rating |
| D10 | **Psionics through alien implants**, with rejection, detection and bleed-through risks; no Psi Lab (§6.3.1) | 2026-12-11 | |
| D11 | **Endgame:** a multi-stage descent into a seed-vessel beneath the Antarctic ice (§3.6) | 2026-12-11 | |
| D12 | **Squad size** starts at 4 and grows to 6 and then 8 through dropship upgrades; drones and robots take slots (§6.5) | 2026-12-11 | |
| D13 | **Roster** of about 15–30, capped by Barracks capacity; recruit pool scales with regional Confidence (§6.5) | 2026-12-11 | |
| D14 | **Campaign start:** a single base in a region the player chooses, each region with a bonus (§4.1) | 2026-12-11 | |
| D15 | **Playable prologue** ("First Response"); its survivors become Vigil's first veterans (§4.1) | 2026-12-11 | |
| D16 | **Vehicles:** recon and support drones plus tracked combat robots at launch; mechs are a stretch goal (§6.6) | 2026-12-11 | |
| D17 | **Air combat:** the range-band minigame with auto-resolve (§8.2) | 2026-12-11 | |
| D18 | **Interceptors** have hardpoints and **named pilots** who gain experience, get wounded, die and are remembered (§8.2) | 2026-12-11 | |
| D19 | **Dropship** gives limited support (flare, supply drop or gun run) and can be driven off by anti-air aliens (§5.7) | 2026-12-11 | |
| D20 | **Meridian's two paths** are different and both winnable; tuned toward similar win rates (§3.5) | 2026-12-11 | |
| D21 | **Meridian is a full human enemy faction** in the mid and late game, with its own units, missions and three-way fights (§3.5) | 2026-12-11 | |
| D22 | **Ending variants** depend on the Meridian path, nations held or won back, and survivors; told through a newsreel epilogue and a memorial roll call (§3.7) | 2026-12-11 | |
| D23 | **Working title: *Deep Vigil*.** The player's force is **Vigil**: soldiers are *Vigilants*, bases are *Watches*, the callsign is *Vigil Actual* | 2026-12-11 | A quick web check found no game conflicts; a formal trademark search is still needed before release |
| D24 | **Licensing:** `docs/` under CC BY-NC 4.0; code, art, audio and branding all rights reserved, which keeps a commercial Steam release open | 2026-12-11 | Contributions from others would need a rights assignment or a contributor agreement |
| D25 | **Alien ecology:** the Bloom is the real organism; species are Gardeners, Brood, Clients, grown war-forms, converts and flora; Veneers are grown from human stock (ALIENS.md) | 2026-12-11 | Draft for review; open questions in ALIENS.md §8 |
| D26 | **Freeing clients:** the late *Severance* research frees captured Whisperers for intel, lore and a non-combat advisor; freed clients never join squads (ALIENS §2.2) | 2026-12-11 | |
| D27 | **Veneer human origin:** hinted by the Act 2 autopsy, confirmed at the Act 3 Meridian black site (ALIENS §2.2) | 2026-12-11 | |
| D28 | **Carriers:** a Suppressant keeps implanted soldiers stable, with Brood-sense and a visible emergence risk that rises each mission (ALIENS §3.5) | 2026-12-11 | |
| D29 | **Hierarch capture** is one telegraphed, retryable story mission; each retry costs time as the Bloom advances (ALIENS §3.9) | 2026-12-11 | |
| D30 | **Alien naming:** soldier slang in barks and the UI; true names and histories revealed by research (ALIENS header) | 2026-12-11 | |
| D31 | **Four weapon tiers** (Conventional, Coherent, Plasma, Bloom-tech), with Bloom-tech in at launch (RESEARCH §4.1) | 2026-12-11 | |
| D32 | **One augment path per soldier:** gene therapy, cybernetics, *or* a psi implant (RESEARCH §4.3) | 2026-12-11 | |
| D33 | **Five materials:** Credits, Alloy, Biomass, Cores, Psi tissue (RESEARCH §2.3) | 2026-12-11 | |
| D34 | **Meridian catalog:** early T2 gear at a premium; it leaks loadouts on the quiet path (RESEARCH §2.3) | 2026-12-11 | |
| D35 | **Insignia:** an open eye with Earth as the iris, in a hex shield; a closed-eye variant marks the fallen (IDENTITY §2) | 2026-12-11 | |
| D36 | **Ranks:** familiar military ranks from Recruit to Major, plus earned Vigil titles (IDENTITY §3) | 2026-12-11 | |
| D37 | **Slang tone:** grunt gallows humor, with barks in three stress tiers (IDENTITY §5–6) | 2026-12-11 | |
| D38 | **Motto:** "Until the dark ends." (IDENTITY §1) | 2026-12-11 | |
