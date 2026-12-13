# Deep Vigil: Alien Roster and Ecology

> **Status:** Draft v0.2, for review. This document is the source of truth for the enemy; [SPEC §7](SPEC.md#7-aliens-placeholder-roster) summarizes it.
> **Names:** all names are placeholders. Every species is designed from its ecology first and its look last. Nothing here reuses another franchise's creatures or names.
> **Naming convention (decided):** the names used here (Whisperer, Drifter, Seeder and so on) are **Vigil soldier slang**, and they are what barks and the UI use. Research reveals each species' **true name** and history in the encyclopedia. For example, the Whisperers turn out to be the *[true name TBD]*, a people who once sang their histories. This reinforces that the aliens were peoples once.

---

## 1. Design principles

1. **Ecology first.** Every species exists because the Concord needs it for something: breeding, harvesting, guarding, controlling or converting. Once players understand the ecology, they can predict the behavior.
2. **Each species asks one tactical question.** Examples: *Can you protect your soldiers' minds? Can you stop the spread? Can you trust the civilians? Can you see what's hunting you?* The player answers with tactics, gear or research.
3. **The source is always killable** (SPEC §7). Every effect that attacks the player's soldiers, civilians or trust has a visible source that can be killed or broken.
4. **Senses are simulated** (SPEC §5.3). Each species has a sense profile, and the AI acts only on what that species could perceive.
5. **Silhouettes first.** Every unit should be identifiable from its outline alone at the default camera zoom, at night, under the tracker. Detail is a bonus, not a requirement.
6. **Colors are coded.**
   - Concord organics are wet black with matte colour markings; they do not glow. The marking colour identifies the role: cyan means psionic, violet means Brood, amber means engineered war-forms. (Creator, 2026-12-13: maybe one type could glow, as a weakness traded for another advantage. Not decided.)
   - Meridian forces use human colors, marked with a corporate white and red.

---

## 2. The Concord's ecology

### 2.1 What the Concord actually is

The "Brood Concord" is not an empire of individuals. The real organism is **the Bloom**, a vast, slow, coral-like living substrate that spreads across worlds and rebuilds their biospheres into something it can live in. Everything the player fights is either **grown by the Bloom** or **captured and repurposed by it**:

| Category | What it is | Members |
|---|---|---|
| **Gardeners** | The Bloom's thinking caste. They plan, choose worlds, and talk to the Bloom through psionics | Hierarchs |
| **Brood** | The Bloom's reproductive line. They create new hosts and nests | Seeders, Drones, Matrons, nests |
| **Clients** | Species from earlier seeded worlds, conquered and remade into servants. Each was once a civilization | Whisperers, Drifters, Bulwarks |
| **Grown war-forms** | Weapons the Bloom grows: half organic, half engineered | Shrouds, Discs, Striders, Lancers |
| **Converts** | Hosts taken from the *current* world | Husks, Veneers |
| **Flora** | The Bloom itself, appearing on maps as terrain and hazards | Creep, spore pods, lantern-bulbs |

### 2.2 The horror underneath

**The client species are what happens to a civilization that loses.** Whisperers, Drifters and Bulwarks were once peoples of their own worlds. The Bloom remade them.

**Humanity's future client form already exists: the Veneers.** They are grown from abducted human stock. Some of that stock was supplied by Meridian (SPEC §3.5). This is why the harvest and abduction missions matter, and it is the emotional core of the mid-game reveal: *these things are made from us.*

Research reveals all of this in stages: autopsies, interrogations and the bleed-through visions of psi-implanted soldiers (SPEC §6.3.1). The player should feel the picture snap into focus over the campaign.

**When the human origin is revealed (decided: hinted in Act 2, confirmed in Act 3):**
- **Act 2 (the hint):** the Veneer autopsy finds **human DNA** in the host frame. Scientists can't explain it, and the encyclopedia entry ends on an uneasy note.
- **Act 3 (the confirmation):** the Meridian black site (SPEC §3.5) shows the growing tanks and the shipping records. The stock came from abductees, and some came from Meridian.
- The two beats build on each other: the player suspects, then knows, then knows who.

**Freeing clients (decided: late research, limited):**
- A late research line, *Severance*, cuts a captured Whisperer off from the web without killing it.
- A **freed client**:
  - Gives intel: Concord plans, and the location of a nest or alien base.
  - Tells the story of its lost world, in encyclopedia entries and short interludes.
  - One of them can stay on as a **non-combat advisor** at a Watch. The advisor gives a small research bonus and comments on new species.
- **Limits:** freed clients never join combat squads. Freeing one costs a captive you could otherwise interrogate, so it is a trade-off. The horror stays; the Severance line adds a sliver of hope.

### 2.3 The seeding cycle drives the missions

| Bloom stage | Ecological purpose | Mission types it generates | Species most active |
|---|---|---|---|
| **Survey** | Sample the biosphere and find hosts | Small landings, abductions | Whisperers, Drifters |
| **Harvest** | Collect biomass and genetic stock | Harvest, abduction, crash sites | Whisperers, Bulwarks, Drifters |
| **Infiltration** | Prepare the host civilization to accept seeding | Infiltration, accord signings, Veneer exposure | Veneers, Whisperer leaders |
| **Seeding** | Plant nests and start Creep | Nest assaults, terror, cocoon rescues | Brood line, Husks, Shrouds |
| **Conversion** | Rebuild regions into Bloom terrain | Converted-zone operations, base attacks | War-forms, Hierarchs, everything |

---

## 3. Species entries

Each entry gives: **role**, **biology**, **senses**, **ranks**, **combat profile**, **abilities**, **weaknesses**, **AI personality**, **research unlocks**, **first appearance**, **distress hook**, and **silhouette and audio cue**.

Numbers are relative bands, not final stats:

| Band | Meaning |
|---|---|
| Very low | Much worse than a rookie |
| Low | Below a rookie |
| Medium | About a rookie |
| High | About a veteran |
| Very high | Beyond any human |

### 3.1 Whisperers: psionic scouts and controllers (client)

- **Role:** the Concord's eyes and voice on a new world, and the first species you meet.
- **Biology:**
  - Small and frail, with enlarged neural crests. They were once a contemplative, communal species.
  - The Bloom grafted a psionic organ onto them, which links every Whisperer within range into a shared perception web.
  - They cannot survive long without the web. A Whisperer cut off from all others becomes disoriented.
- **Senses:**
  - Normal sight, poor in darkness.
  - **Shared sight:** each Whisperer sees what every linked Whisperer sees.
  - Late ranks detect psi-implanted soldiers through walls.
- **Ranks:**
  - **Listener:** a basic soldier.
  - **Speaker:** a field leader. Causes panic and links nearby aliens.
  - **Cantor:** a commander. Mind control. The **live capture** that drives the story.
- **Combat profile:**

  | HP | Armor | Mobility | Aim | Resolve |
  |---|---|---|---|---|
  | Very low | None | Medium | Medium | Low alone, high in the web |

- **Abilities:**
  - **Link:** shared vision.
  - **Unnerve** (Speaker): a morale attack on one soldier.
  - **Dominate** (Cantor): mind control. It breaks when the Cantor dies or is stunned.
  - **Chorus:** three or more Whisperers in range boost each other's psionic attacks.
- **Weaknesses:**
  - Fragile.
  - **Isolation:** killing every other Whisperer in range leaves the last one disoriented. It loses its next turn and takes a heavy aim penalty.
  - Psi Dampen shuts down their attacks.
- **AI personality:** cautious. Keeps distance, holds the back line, and prioritizes soldiers with low Resolve.
- **Research unlocks:**
  - Autopsy: Psionic Organ (needed for psi defenses).
  - Interrogating a Speaker gives *Concord Language Fragments*.
  - Interrogating a Cantor gives the *Web Decoder* (signal-decoding sensors) and the first psi implant research.
- **First appearance:** Act 1.
- **Distress hook:** a soldier you love turns their rifle on the squad.
- **Silhouette and audio:** a small, hunched shape with a cyan-marked crest. A rustling, overlapping whisper that rises in pitch when psionics are in use.

### 3.2 Drifters: aerial skirmishers (client)

- **Role:** mobile harassers and spotters.
- **Biology:**
  - Light, gas-bladder bodies that float on a buoyant gas the Bloom grows inside them.
  - Once a species that lived in the canopy of a gas giant's moon.
  - Their weapon is a grafted bio-launcher.
- **Senses:**
  - Excellent sight in daylight, poor at night.
  - They spot from above, ignoring low walls.
- **Ranks:**
  - **Skirr:** a basic skirmisher.
  - **Spotter:** marks targets for other aliens.
  - **Pilot:** a craft crew member. Capturing one reveals craft navigation.
- **Combat profile:**

  | HP | Armor | Mobility | Aim |
  |---|---|---|---|
  | Low | Very low | Very high (flight) | Low |

- **Abilities:**
  - **Hover:** ignores terrain and takes high ground.
  - **Mark:** a marked soldier is easier to hit for all aliens.
  - **Drop:** a dive attack.
- **Weaknesses:**
  - **Fire and explosives** rupture the gas bladder. The Drifter dies in a burst that can set fires.
  - Darkness ruins their spotting.
  - Easy to hit from below.
- **AI personality:** opportunist. Circles the edges and goes for exposed flanks.
- **Research unlocks:**
  - Autopsy: Buoyancy Gland (leads to late-game flight armor).
  - Capturing a Pilot gives *Craft Navigation* (a prerequisite for advanced interceptors).
- **First appearance:** Act 1.
- **Silhouette and audio:** a drooping, jellyfish-like shape with trailing limbs. Wet flapping and a hiss of gas.

### 3.3 Bulwarks: heavy shock troops (client)

- **Role:** the Concord's line infantry and breachers.
- **Biology:**
  - Massive, with layered keratin and chitin plates.
  - Once a warrior culture. The Bloom kept its aggression and removed its fear.
  - Plates regrow between missions, so survivors return tougher.
- **Senses:** average sight, and good hearing that reacts to noise.
- **Ranks:**
  - **Trooper:** basic infantry.
  - **Breaker:** charges and smashes walls.
  - **Warden:** guards nests and VIP aliens, and gets reaction-fire bonuses.
- **Combat profile:**

  | HP | Armor | Mobility | Aim | Resolve |
  |---|---|---|---|---|
  | Very high | High | Low | Medium | Immune to panic |

- **Abilities:**
  - **Charge:** moves through light walls and cover, destroying them.
  - **Brace:** reduces incoming damage, but the Bulwark can't move that turn.
  - **Suppressive fire.**
- **Weaknesses:**
  - Slow.
  - **Psionic attacks hit hard:** they have no mental defenses left.
  - Armor-shredding rounds and plasma strip their plates.
- **AI personality:** relentless. Advances steadily and goes straight through walls toward the noise.
- **Research unlocks:**
  - Autopsy: Plate Lattice (composite armor).
  - Interrogating a Warden reveals nest locations.
- **First appearance:** late Act 1 to Act 2.
- **Silhouette and audio:** a hunched, shield-shouldered mass. Heavy footfalls you can hear on the tracker before you see them.

### 3.4 Veneers: human-passing infiltrators (convert)

- **Role:** prepare the host civilization. They sit inside governments, crowds, and potentially **your own roster** (SPEC §7, paranoia).
- **Biology:**
  - Grown from abducted human stock on a Bloom-tissue frame.
  - Outwardly human, but with tells: body temperature slightly low, heart rate slightly irregular.
  - Under pressure or when commanded, the frame **unfolds** into a combat form.
- **Senses:** human-normal, plus a psionic link to the nearest Whisperer web.
- **Ranks:**
  - **Sleeper:** passive, lives a cover life.
  - **Agent:** gathers intel and sabotages.
  - **Unfolded:** the revealed combat form.
- **Combat profile (Unfolded):**

  | HP | Armor | Mobility | Aim |
  |---|---|---|---|
  | Medium | Low | High | High (they keep their host's motor skills) |

- **Abilities:**
  - **Disguise:** appears as a civilian or a friendly unit until revealed.
  - **Reveal ambush:** a free attack when it unfolds.
  - **Relay:** calls nearby aliens.
- **Weaknesses:**
  - **Detectable** by scanners, thermal optics, and a psi soldier's Read.
  - In combat form they are fragile against fire.
  - Stun keeps the frame from unfolding, which allows a capture.
- **AI personality:** patient. Waits for the worst possible moment to reveal itself.
- **Fairness rules:** some tells are always present (SPEC §7). Scanner research makes the tells more visible. A Veneer can't reveal itself on the same turn a scan would have caught it.
- **Research unlocks:**
  - Autopsy: Host Frame, which **reveals the human origin**. A key story beat.
  - Capturing an Agent gives *Accord Network* intel (leads to Meridian evidence) and better screening.
- **First appearance:** Act 2 (as civilians), Act 3 (inside Vigil).
- **Distress hook:** who do you shoot? And who did they used to be?
- **Silhouette and audio:**
  - Disguised: a normal human.
  - Unfolded: the human outline splits open into a too-tall, ribbed frame with violet markings.
  - A wet tearing sound, and the tracker suddenly showing a blip where a "civilian" was.

### 3.5 The Brood line: reproduction (Brood)

This is the Concord's breeding cycle. It is **the signature horror**, and it drives implantation and nest missions.

#### Seeder

- **Role:** finds hosts and implants embryos.
- **Biology:** small, fast and low to the ground. It leaps onto a target and **implants**, and the victim becomes *Implanted* (SPEC §7). Afterward it is spent and sluggish.
- **Senses:** heat-sensing. **It can't see cold or stationary targets well**, so a soldier who stays still is harder for it to find. It hears footsteps.
- **Combat profile:**

  | HP | Armor | Mobility |
  |---|---|---|
  | Very low | None | Very high |

  It hides in vents, Creep and dark corners.
- **Abilities:**
  - **Leap:** a long jump onto a target.
  - **Implant:** succeeds on a hit unless the target wears sealed armor (later research) or a Corpsman removes it within the same turn.
- **Weaknesses:**
  - One hit kills it.
  - Stillness and cold disguise soldiers from it.
  - Thermal sensors reveal it.
- **AI personality:** stalker. Approaches through hidden routes and strikes the most isolated soldier.
- **Research unlocks:** Autopsy: Implant Mechanism, which leads to *Implant Extraction* surgery and, later, sealed armor and the *Suppressant*.

#### Carriers (decided)

If extraction fails or is skipped, a researched **Suppressant** can keep an implanted soldier stable as a **Carrier** instead of losing them.

- **Benefit, "Brood-sense":** the Carrier senses Brood units (Seeders, Drones, Matrons) within a short radius, even through walls. They show on the tracker with their identity, which is rare and valuable.
- **Risk:**
  - Each mission rolls an **emergence chance**, which is shown to the player and rises with every deployment.
  - Bad signs appear in barks, portraits and the biomonitor as the chance climbs.
  - If emergence happens mid-mission, the soldier is lost and a Drone appears beside the squad.
- **The decision:** retire the Carrier (they live, off the roster, and can be visited in the Infirmary), keep deploying them, or schedule late surgery, which has a lower survival chance than early surgery.
- **Drawbacks:** Carriers are unsettling to their squadmates (a small morale penalty when adjacent) and are prime targets for Matrons.

#### Drone

- **Role:** the Brood's hunter and soldier. It hatches from an implanted host.
- **Biology:** grown inside a host over days. It is born adult, fast and aggressive.
- **Blood:**
  - **Corrosive.** Its blood eats through floors and armor over several turns (SPEC §5.5).
  - Killing one at close range splashes acid on everyone adjacent.
- **Senses:** heat sight plus hearing. It ignores darkness.
- **Combat profile:**

  | HP | Armor | Mobility | Melee |
  |---|---|---|---|
  | Medium | Medium | Very high | High |

  It climbs walls and moves through vents.
- **Abilities:**
  - **Pounce.**
  - **Drag:** pulls a downed soldier toward the nest. Rescue them before they reach it, or they are lost.
  - **Wall-run.**
- **Weaknesses:**
  - Fire.
  - Open ground, where it has nowhere to approach from cover.
  - Sentry guns covering approach corridors.
- **AI personality:** pack hunter. Uses vents and walls to reach your flanks, and swarms once it engages.
- **Research unlocks:** Autopsy: Acid Glands, which lead to corrosive weapons and acid-resistant armor coatings.
- **First appearance:** the prologue, then Act 2 onward.
- **Silhouette and audio:** a long, low, many-jointed shape with a violet sheen. A dry clicking that speeds up when it hunts.

#### Matron

- **Role:** a nest's reproductive heart. Each nest has exactly one.
- **Biology:**
  - Huge and mostly immobile, fused into the nest substrate. It produces Seeders, cocoons hosts, and pushes Creep outward.
  - **Killing a Matron stops conversion in her nest** (the source is killable). Cocooned civilians can then be saved and nearby Husks collapse.
- **Senses:** feels vibration through the Creep, so she knows where anything touching Creep is.
- **Combat profile:**

  | HP | Armor | Mobility |
  |---|---|---|
  | Very high | High | None |

  She is defended by everything in the nest.
- **Abilities:**
  - **Brood:** spawns Seeders each turn.
  - **Spore burst:** an area attack.
  - **Summon:** calls all Drones in the nest.
- **Weaknesses:**
  - Can't move.
  - Fire and incendiaries.
  - Her egg-sacs are a weak point that called shots can target.
- **Research unlocks:** Capturing a Matron (late, very hard) leads to the *Husk Reversal* cure.
- **First appearance:** Act 3, in nest missions.
- **Matron of Matrons:** one is at the core of the Antarctic seed-vessel (SPEC §3.6).

#### Nest structures (map objects)

| Structure | What it does |
|---|---|
| **Egg clusters** | Hatch Seeders when soldiers come near. Burn them to clear |
| **Cocoons** | Hold living civilians or captured soldiers. They can be cut free; it costs pips and is noisy |
| **Creep** | The Bloom carpet. Slows movement, carries vibration to the Matron, and hides Seeders |

### 3.6 Husks: converted humans (convert)

- **Role:** expendable masses, and a weapon made of the world's own people.
- **Biology:**
  - Humans overtaken by Bloom spores, either from cocoons or from a spore-burst wound. Their bodies are puppeted by Bloom tissue.
  - **Early Husks can be saved:** with the Husk Reversal research, stunning and extracting a Husk can return the person, traumatized.
- **Senses:** hearing only.
- **Combat profile:**

  | HP | Armor | Mobility | Melee |
  |---|---|---|---|
  | Low | None | Low | Medium |

  They come in large numbers.
- **Abilities:**
  - **Spore wound:** a soldier hit by a Husk has a chance of a *spore infection*, which needs treatment at base.
  - **Swarm:** Husks surround and grab.
- **The headshot rule** (from the Lost in *War of the Chosen*): a Husk kill refunds the pip spent, so one soldier can chain kills while their ammo lasts.
- **Weaknesses:**
  - Noise draws them, which also means noise can be used to lure them.
  - Fire.
  - Killing the nest's Matron collapses nearby Husks.
- **AI personality:** horde. Moves toward the loudest sound.
- **First appearance:** Act 2 (terror missions).
- **Distress hook:** you may recognize faces: civilians from a mission you failed, or a captured soldier.

### 3.7 Shrouds: cloaked stalkers (grown war-form)

- **Role:** a hunter that takes soldiers. A grown weapon modeled on the apex predators of an earlier world.
- **Biology:**
  - A long, sinewy body with light-bending skin that makes it **invisible to optical sight** while it moves slowly.
  - Thermal vision.
  - It carries captured soldiers off to cocoons.
- **Senses:** thermal (sees through smoke and darkness), plus excellent hearing.
- **Combat profile:**

  | HP | Armor | Mobility | Melee |
  |---|---|---|---|
  | Medium | Low | High | Very high |

- **Abilities:**
  - **Cloak:** invisible to sight. The motion tracker shows it while it moves; it disappears from the tracker when still.
  - **Snatch:** grabs an isolated soldier and drags them away. The squad has a few turns to follow the blood trail before the soldier is cocooned. This leads to a rescue mission or a Husk later.
- **Weaknesses:**
  - **Thermal optics and flares disrupt the cloak.** Flares show its outline.
  - Fire reveals it.
  - Bonded pairs adjacent to each other can't be snatched.
- **AI personality:** predator. Shadows the squad and waits for a straggler.
- **Research unlocks:** Autopsy: Refractive Skin, which leads to late-game cloak armor.
- **First appearance:** Act 3.
- **Distress hook:** a soldier vanishes mid-mission. Do you split the squad to chase them?
- **Silhouette and audio:**
  - The shimmer of a heat haze, visible only when it moves.
  - A low purr picked up by the tracker's audio.
  - Footsteps that stop when you stop.

### 3.8 Discs, Striders and Lancers: war machines (grown war-forms)

The Bloom grows these **bio-mechanical weapons** around organic cores. They are all **vulnerable to EMP and to attacks on the core**.

| Unit | Role | Profile | Signature ability | Weakness | First appearance |
|---|---|---|---|---|---|
| **Disc** | Fast hover-support | Medium HP, high armor, flies | Plasma bolts. **Bursts when destroyed**, damaging everything nearby | EMP; kill it away from your squad | Act 2 |
| **Strider** | Heavy walker and siege unit | Very high HP and armor, slow | A main gun that destroys terrain, and a crushing stomp | EMP; called shots at its leg joints bring it down | Act 3–4 |
| **Lancer** | **Anti-air** and long-range artillery | Low HP, medium armor, immobile once rooted | **Drives off or damages the dropship** (SPEC §5.7), and lobs spore artillery | Can't move once rooted; flanking | Act 2 onward (story missions, nests) |

### 3.9 Hierarchs: the gardeners (ruling caste)

- **Role:** the Bloom's planners and voice. They are rarely on the field, and every appearance is an event.
- **Biology:**
  - Tall, slow and nearly weightless, carried on psionic fields.
  - Their bodies are mostly neural tissue in an exoskeleton of grown crystal.
  - They are the source of psi-implant tissue (SPEC §6.3.1).
- **Senses:** full psionic perception. They sense every mind within a large radius and **see psi-implanted soldiers from anywhere on the map**.
- **Combat profile:**

  | HP | Armor | Psi |
  |---|---|---|
  | High | Psionic shield | Very high |

  It teleports short distances.
- **Abilities:**
  - **Mass Unnerve.**
  - **Dominate**, at range.
  - **Psi Shield:** projected onto allies.
  - **Reach:** targets an implanted soldier anywhere on the map.
- **Weaknesses:**
  - **Physical damage once the shield breaks.** Break it with Psi Dampen, or by concentrating fire.
  - Stun once shields are down, which allows the endgame capture.
- **AI personality:** puppeteer. Stays back, controls the battlefield, and turns your strongest soldiers against you.
- **Research unlocks:**
  - Interrogating a captured Hierarch confirms the **seed-vessel location** (SPEC §3.6) and unlocks advanced implants.
  - **The capture (decided: one story mission).** Once the prerequisites are met (Web Decoder, a Matron killed or captured, and psi implants), intel points to a Hierarch visiting a converted zone. The capture mission is a dedicated, telegraphed ambush.
  - If the mission fails, it **can be retried**, but each retry costs time while the Bloom advances. The gate is hard but never a grind of random hunts.
  - Autopsy: Crystal Exoskeleton, which leads to psi shielding.
- **First appearance:** late Act 3 (glimpsed), Act 4–5 (combat).

### 3.10 Bloom flora (terrain and hazards)

| Flora | Effect | How to counter it |
|---|---|---|
| **Creep** | Slows movement, hides Seeders, carries vibration to the Matron, and spreads every turn on nest maps | Fire burns it back. Researched herbicide grenades |
| **Spore pods** | Burst when shot or approached, causing a spore-infection risk and blocking sight | Shoot them from range. Sealed armor |
| **Lantern-bulbs** | Glow softly. They light the area for *aliens* and lure curious civilians | Destroy them to darken the area |
| **Bloom pillars** | Hard, coral-like cover that regrows slowly | Explosives. Corrosive rounds |

---

## 4. Damage types and counters

| | Ballistic | Laser | Plasma | Fire | EMP | Stun | Psi |
|---|---|---|---|---|---|---|---|
| Whisperer | ● | ● | ● | ● | — | ● capture | ◐ resists |
| Drifter | ● | ● | ● | ▲ bursts | — | ● | ● |
| Bulwark | ◐ armor | ● | ▲ shreds | ◐ | — | ◐ | ▲ |
| Veneer (unfolded) | ● | ● | ● | ▲ | — | ● stops the unfold | ● |
| Seeder | ▲ | ▲ | ▲ | ▲ | — | ● | ● |
| Drone | ● acid splash | ● | ● | ▲ | — | ◐ | ● |
| Matron | ◐ | ● | ● | ▲ | — | ◐ late | ◐ |
| Husk | ● | ● | ● | ▲ | — | ● can be saved | ● |
| Shroud | ● | ● | ● | ▲ reveals | — | ● | ● |
| Disc / Strider / Lancer | ◐ | ● | ● | ◐ | ▲ | — | — |
| Hierarch | ◐ shield | ◐ shield | ● | ◐ | — | ● when unshielded | ◐ |

Legend: ▲ weak to it, ● normal, ◐ resists, — immune or not applicable.

---

## 5. Capture and research gates

| Live capture | Unlocks |
|---|---|
| Any species, first capture | Encyclopedia biology entry; that species' senses shown in the UI |
| Whisperer **Speaker** | Concord Language Fragments (needed to decode signals) |
| Whisperer **Cantor** | Web Decoder (sensors reveal UFO mission and destination); psi implant research |
| Drifter **Pilot** | Craft Navigation, which leads to advanced interceptors |
| Bulwark **Warden** | Nest locations on the globe |
| Veneer **Agent** | Accord Network (leads to Meridian evidence); better screening |
| **Matron** | Husk Reversal |
| **Hierarch** | Seed-vessel location; advanced implants (the endgame gate) |

Stun tools come early: a shock baton and stun grenades, then a researched stun projector. Containment capacity limits how many captives you can hold, so you have to choose what to keep.

---

## 6. Campaign escalation

| Act | New threats | Typical mission mix |
|---|---|---|
| **Prologue** | One Brood Drone (unexplained) | — |
| **1. First Contact** | Whisperer Listeners and Speakers, Drifters | Small landings, crash sites, first abductions |
| **2. Open War** | Bulwarks, Discs, Husks, Veneers among civilians, Lancers, Drones in the field | Terror, harvest, crash sites, first Veneer exposures |
| **3. The Bloom** | Seeders, Matrons and nests, Shrouds, Cantors, Veneers inside Vigil, the first Hierarch glimpse | Nest assaults, cocoon rescues, Meridian reveal, infiltration |
| **4. Counteroffensive** | Striders, Hierarchs in combat, Meridian forces (SPEC §3.5) | Alien base raids, Meridian black sites, three-way fights |
| **5. The Source** | Everything, plus the Matron of Matrons | The Antarctic descent |

Ranks escalate *within* species over time, from Listener to Speaker to Cantor and so on. Escalation also scales with player strength (SPEC §8.6).

---

## 7. Encounter composition

Rules for the Mission Generator. It reads these from data; they are not hard-coded.

- **Every encounter group has an ecological job:** a patrol, a harvest team, a nest guard, or a hunting pack. That job decides its starting position and its awareness state (SPEC §5.3).
- **Whisperers rarely appear alone:** they need the web. A harvest team is typically 2–3 Whisperers plus a Bulwark escort.
- **Brood units appear on Creep or near nests,** except for Shrouds and escaped Drones.
- **Veneers are placed among civilians,** with a per-mission count shown to the player only once scanners are researched (as "possible infiltrators: 2").
- **A Lancer is placed when the mission needs pressure on the dropship,** and it is always reachable.
- **Group size scales with squad size** (SPEC §6.5) and with the difficulty settings.

---

## 8. Open questions

All five original questions are decided:

1. ~~Freeing clients~~: late research, limited, with non-combat advisors only (§2.2).
2. ~~Human-origin reveal~~: hinted in Act 2, confirmed in Act 3 (§2.2).
3. ~~Carriers~~: yes, with a Suppressant and a rising emergence risk (§3.5).
4. ~~Hierarch capture~~: one retryable story mission (§3.9).
5. ~~Naming~~: soldier slang in the UI, true names revealed by research (header).

New questions:

6. **The true names and histories** of the three client species: write them now, or during content production?
7. **Freed-client advisor:** a single fixed character, or whichever client you free first?
