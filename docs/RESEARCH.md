# Deep Vigil: Research and Tech Tree

> **Status:** Draft v0.2, for review.
> **Related docs:** SPEC [§8.4](SPEC.md#84-research-and-engineering) covers the system rules. [ALIENS.md](ALIENS.md) defines the autopsy and capture sources.
> **Names:** item names are placeholders. Numbers are relative or illustrative until balancing.

---

## 1. Design principles

1. **Research is the turning point of the war.** The arc goes from reacting with conventional gear to taking the fight to the aliens with their own technology. Each tier should feel like a different game, not +10% damage.
2. **Information first.** Many of the most important projects reveal things rather than kill things: alien senses shown in the UI, mission intent on the globe, infiltrator tells, nest locations. Knowledge is power (SPEC pillar 2).
3. **Gates come from the field.** Breakthroughs need **artifacts, autopsies and live captures**, not just time. What the squad brings home sets the research pace (from the original game).
4. **Every alien technology has a price.** Each one carries an *interface cost* (SPEC §8.4): risk, upkeep or a drawback, shown honestly before you commit.
5. **No dead ends and no unwinnable trees.** The original game could leave players stuck after bad research choices. Here:
   - Every required story gate has at least one guaranteed source.
   - The game warns you when a project is the only path to something.
   - Research can be paused and resumed without losing progress.
6. **Honest numbers.** Project costs are exact and visible in scientist-days, with no hidden ±50% roll. The encyclopedia shows real stats.
7. **Choices, not checklists.** Some branches compete for the same scarce materials, so two campaigns should end with different arsenals.

---

## 2. Systems

### 2.1 Research

- **Capacity:**
  - **Scientists** work in **Laboratories** (about 10 per lab, with adjacency bonuses, SPEC §8.3).
  - Project cost is in **scientist-days**. Assigning more scientists shortens a project, with diminishing returns above a per-project cap.
- **Prerequisites** come in five kinds:

  | Kind | Example |
  |---|---|
  | **Research** | Another project |
  | **Artifact** | A recovered item, such as a plasma weapon or a power core |
  | **Autopsy** | A corpse of that species |
  | **Interrogation** | A live capture of a specific rank (ALIENS §5) |
  | **Event** | A story beat, such as the Meridian reveal |

- **Field Insight:** the first kill or capture of a new species, or the first use of a new item, gives a visible **discount** on related projects. This rewards engaging with new threats instead of avoiding them.
- **Parallel work:** several projects can run at once. Splitting scientists is the player's call.

### 2.2 Engineering (manufacturing)

- **Capacity:** **engineers** in **Workshops**. Items cost credits, materials, engineer-days and workshop space.
- **Per-item manufacturing,** from the original. Your arsenal is physical, so losing a soldier on a mission loses their gear.
- **No busywork** (SPEC §2):
  - **Persistent loadouts** with **auto-restock** from stores.
  - **Auto-refit:** when a better version is researched, equipped items can be upgraded in bulk for the difference in cost.
  - Batch orders.
- **Repair:** robots, drones and interceptors are repaired by engineers, not healed.

### 2.3 Materials

| Material | Source | Used for |
|---|---|---|
| **Credits** | Funding, sales | Everything |
| **Alloy** | Salvaged hull plating from craft and war-forms | Armor, craft hulls, coherent weapon housings |
| **Biomass** | Alien corpses and tissue | Medical, Bloom-tech, Suppressant, armor coatings |
| **Cores** | Power cores from craft, Discs, Striders and Lancers | Plasma weapons, powered frames, advanced craft, shields. **The scarcest strategic resource** |
| **Psi tissue** | Captured Cantors and Hierarchs, cultured in Containment | Psi implants, Dampeners, psi shielding |

- **Salvage depends on how the fight went.** A craft brought down gently in the air (SPEC §8.2), terrain left mostly intact, and fewer explosives all mean more Alloy and Cores recovered. Blowing everything up has a material cost.
- **Selling:** surplus can be sold, but **market saturation** (SPEC §8.4) drops prices as you sell more of an item, and prices recover over time. This blocks the original game's manufacture-to-sell exploit.
- **Meridian supply line (decided: early T2 gear at a premium):** until the Meridian reveal (SPEC §3.5), the player can **buy** from Meridian **before researching it themselves**, at high prices:
  - composite plate
  - recon and medical drones
  - Talon airframe parts
  - coherent sidearms

  Meridian gear performs *suspiciously* well against certain aliens. That is a foreshadowing clue the player can notice in hindsight.
  - **If you expose Meridian,** the catalog disappears, and gear you already bought stays.
  - **If you use Meridian quietly,** the catalog stays, but every purchase leaks your loadouts to the aliens, which sharpens their countermoves.

---

## 3. The tree at a glance

```mermaid
flowchart LR
  subgraph Act1["Act 1: Conventional"]
    C[Conventional arms] --> CO[Coherent weapons]
    A0[Ballistic vest] --> A1[Composite plate]
    S0[Motion tracker] --> S1[Thermal optics]
  end
  subgraph Act2["Act 2: First alien tech"]
    CO --> PL[Plasma weapons]
    A1 --> A2[Sealed suit]
    S1 --> SC[Infiltrator scanner]
    WEB[Web Decoder]
  end
  subgraph Act3["Act 3: Bloom-tech"]
    PL --> BT[Bloom-tech weapons]
    A2 --> A3[Powered frame]
    PSI[Psi implant]
    SEV[Severance]
    HR[Husk Reversal]
  end
  subgraph Act45["Acts 4–5: Endgame"]
    A3 --> A4[Refractive / Buoyant suits]
    PSI --> PSI2[Advanced implants]
    LOC[Seed-vessel location] --> DESC[Descent kit]
  end
  CANTOR([Capture: Cantor]) --> WEB & PSI
  CORE([Artifact: Core]) --> PL & A3
  MATRON([Capture: Matron]) --> HR
  HIER([Capture: Hierarch]) --> LOC & PSI2
```

---

## 4. Research tracks

Tiers are **T1** (start), **T2** (Act 2), **T3** (Act 3), **T4** (Acts 4–5). A tracked item always needs the previous tier of its track as well.

### 4.1 Weapons

| Tier | Family | Members | Gate | Interface cost |
|---|---|---|---|---|
| **T1** | **Conventional** (ballistic) | Rifle, carbine, shotgun, LMG, marksman rifle, pistol, frag grenade, rocket launcher, shaped breaching charge | Start | None. Cheap and reliable, but weak against armor and wasteful against Bulwarks |
| **T2** | **Coherent** (laser-class, human-built with alien optics) | Coherent rifle, carbine, marksman lance, coherent sidearm | Research *Alien Optics* (Drifter or Whisperer autopsy) and Alloy | **Heat:** firing builds heat. An overheated weapon skips one shot to vent. No ammo, but sustained fire is limited |
| **T3** | **Plasma** (reverse-engineered) | Plasma rifle, plasma caster (heavy), plasma pistol | **Artifact:** a recovered plasma weapon, plus a Core | **Cell volatility:** each weapon uses a Core-cell. A soldier who goes down carrying one has a shown chance of a **cell rupture** (a small explosion), which echoes the original's primed grenades. Core upkeep per mission |
| **T4** | **Bloom-tech** (grown weapons) | Corrosive needler (armor-shredding over time), spore mortar, Severance blade | Research *Bloom Cultivation* (Matron autopsy) and Biomass | **Living weapons:** each needs Biomass "feeding" between missions. Contamination risk at a base without enough Containment capacity |

**Special lines,** which run alongside the main tiers:

| Line | Progression | Purpose |
|---|---|---|
| **Stun** | Shock baton (T1) → stun grenade (T1) → stun projector (T2) → Lash (psi, T3) | Live captures (ALIENS §5) |
| **Incendiary** | Flamethrower and incendiary grenade (T1) → thermite charge (T2) → plasma flamer (T3) | Burns Creep, nests, Drones, Husks; reveals Shrouds |
| **EMP** | EMP grenade (T2, needs a Disc autopsy) → EMP rounds (T3) | War-forms (Discs, Striders, Lancers) |
| **Suppressed** | Suppressor attachments (T1) → silent coherent rifle (T2) | Low noise radius, which draws fewer Husks and keeps concealment |
| **Herbicide** | Herbicide grenade (T2, needs Creep sample) → Creep burner (T3) | Clears Bloom flora |
| **Sentries** | Ballistic sentry (T1, Technician) → coherent sentry (T2) → plasma sentry (T3) | Covers corridors; ammo counters |

### 4.2 Armor

Soldiers choose **one armor** per mission. Upper tiers **branch**.

| Tier | Armor | Gate | Effect | Interface cost |
|---|---|---|---|---|
| **T1** | **Ballistic vest** | Start | Light damage reduction | None |
| **T2** | **Composite plate** | *Plate Lattice* (Bulwark autopsy) and Alloy | Solid damage reduction | Heavier: reduces carry capacity |
| **T2** | **Sealed suit** | *Implant Mechanism* (Seeder autopsy) and *Acid Glands* (Drone autopsy) | **Blocks implantation and spore infection**, resists acid | Muffled senses: shorter hearing range for the wearer and a small sight penalty in the dark |
| **T3** | **Powered frame** | Core and *Grown Actuators* (Strider autopsy) | Heavy protection, carries heavy weapons with no penalty, punches through light walls | Needs a **Core** per frame. **Loud**, with a large noise radius. Too bulky for vents or crawlspaces |
| **T4** | **Refractive suit** | *Refractive Skin* (Shroud autopsy) and a Core | Cloak while moving slowly (like the Shroud) | **Psionic aliens see it more easily.** Low armor |
| **T4** | **Buoyant suit** | *Buoyancy Gland* (Drifter autopsy) and powered frame research | Flight and high ground anywhere | Fire and explosives can rupture the suit's lift cells |

### 4.3 Medical and body modification

| Tier | Project | Gate | Effect | Interface cost |
|---|---|---|---|---|
| T1 | **Trauma kit** | Start | Stabilize, stop bleeding | — |
| T1 | **Field surgery** | Research | Treat critical wounds in the field | — |
| T2 | **Implant Extraction** | *Implant Mechanism* | Surgery to remove an implant at a Medical Bay (ALIENS §3.5) | Long recovery; trauma risk |
| T2 | **Combat stims** | Biomass | Temporary pip or aim boost | Fatigue afterward |
| T2 | **Trauma therapy** | Research | Faster removal of trauma traits | — |
| T3 | **Suppressant** | Implant Extraction and Biomass | Keeps Carriers stable (ALIENS §3.5) | Emergence risk rises each mission |
| T3 | **Husk Reversal** | **Capture: Matron** | Stunned and extracted Husks can be saved | Saved people return traumatized; Medical Bay time |
| T3 | **Gene therapy** (augment) | Research and Biomass | Permanent stat boost to one area (vision, reflexes, toughness) | **Irreversible.** Fatigue recovery slows |
| T3 | **Cybernetics** (augment) | Alloy and a Core | Replace a critically injured limb, or add a combat implant | **Irreversible** |

**One augment path per soldier (decided).** Each soldier can take **only one** of gene therapy, cybernetics, or a psi implant (§4.5). The choice is permanent, so every augmented veteran is distinct. A cybernetic limb replacement for a critical injury also counts as choosing the cybernetics path.

### 4.4 Sensors and intel

| Tier | Project | Gate | Effect |
|---|---|---|---|
| T1 | **Motion tracker** | Start | Motion blips, not identity (SPEC §5.2) |
| T1 | **Ground radar** (base) | Start | UFO detection |
| T2 | **Thermal optics** | Research | Sees warm, still targets; disrupts Shroud cloaks |
| T2 | **Infiltrator scanner** | *Host Frame* (Veneer autopsy) | Screens recruits and civilians; shows the "possible infiltrators" count (ALIENS §7) |
| T2 | **Species sense profiles** | First capture of each species | Shows that species' senses and sight cones in the UI (SPEC §5.3) |
| T2 | **Concord Language** | **Capture: Speaker** | Prerequisite for decoding; lore |
| T2 | **Web Decoder** | **Capture: Cantor** and Concord Language | Sensors reveal UFO mission, crew and destination (SPEC §8.2) |
| T3 | **Seismic sensors** | Research | The tracker detects burrowers and Brood under Creep |
| T3 | **Orbital uplink** | Alloy and a Core | Global detection coverage |
| T3 | **Accord Network** | **Capture: Agent** | Meridian evidence; reveals defection risks on the globe |
| T3 | **Nest triangulation** | **Capture: Warden** | Reveals nest locations on the globe |

### 4.5 Psionics

| Tier | Project | Gate | Effect | Interface cost |
|---|---|---|---|---|
| T2 | **Psionic Organ** (study) | Whisperer autopsy | Unlocks psi defenses | — |
| T2 | **Psi Dampener** (worn) | Psionic Organ | Resist panic and mind control | Takes an item slot |
| T3 | **Psi Compatibility scan** | Psionic Organ | Reveals each soldier's Psi Compatibility | — |
| T3 | **Psi implant** | **Capture: Cantor** and psi tissue | Creates Psi Operatives (SPEC §6.3.1) | Rejection, detection, bleed-through. Counts as the soldier's one augment path (§4.3) |
| T3 | **Mind Shield** (base facility) | Psi implant | Protects a Watch from psionic attack and hides it from the Bloom | Large power draw |
| T4 | **Advanced implants** | **Capture: Hierarch** | Dominate; longer range; implant upgrades | Stronger Hierarch Reach in the endgame |
| T4 | **Psi shielding** | *Crystal Exoskeleton* (Hierarch autopsy) | Squad-wide psi barrier ability | — |

### 4.6 Craft (air war)

| Tier | Interceptor | Gate | Notes |
|---|---|---|---|
| T1 | **Kestrel** | Start | Conventional jet. Missiles and autocannon |
| T2 | **Talon** | Alloy and *Craft Navigation* (**Capture: Pilot**) | Alloy hull, longer range, 3 hardpoints |
| T3 | **Corsair** | A Core and *Grown Propulsion* (Disc autopsy) | Fast, can chase large UFOs, 4 hardpoints |
| T4 | **Seraph** | Several Cores and Hierarch tech | Late-game hunter-killer, can engage over converted zones |

**Craft weapons:**

| Weapon | Tier | Gate |
|---|---|---|
| Missiles | T1 | Start |
| Autocannon | T1 | Start |
| Coherent cannon | T2 | Coherent research |
| Plasma lance | T3 | Plasma research |
| Core torpedo | T4 | Several Cores |

**Craft modules:** armor plating, extra fuel tanks, ECM, sensor pod, afterburner.

**Dropship upgrades:**

| Upgrade | Effect | Gate |
|---|---|---|
| Cabin I | 6 squad slots | Engineering |
| Cabin II | 8 squad slots | Needs Alloy and a Core |
| Armored hull | Survives Lancer fire | |
| Support package | Shorter cooldowns for flare drops, supply drops and gun runs | |
| Stealth plating | Less often driven off | |
| **Drop pods** | Fast, scattered insertion | T3 |

### 4.7 Vehicles

| Tier | Vehicle | Gate |
|---|---|---|
| T1 | Recon drone | Start |
| T2 | Medical / support drone | Field surgery and Alloy |
| T2 | Tracked combat robot | Alloy and engineering |
| T3 | Heavy tracked robot | A Core; can mount plasma |
| Stretch | Mech frame | Powered frame research (SPEC §6.6) |

### 4.8 Base and facilities

| Tier | Facility | Gate |
|---|---|---|
| T1 | Laboratory, Workshop, Barracks, Hangar, Medical Bay, Containment, Ground Radar, Generator | Start |
| T2 | Sensor Array (upgrade), Training Range, missile defense battery | Research |
| T2 | Bio-Containment (needed for Bloom-tech and storing Matrons) | Biomass research |
| T3 | Core Generator (more power), coherent and plasma defense batteries, Mind Shield | Core and research |
| T4 | Grav-shield (holds an attacking craft off the Watch), Orbital Uplink | Several Cores and Hierarch tech |

### 4.9 Story and strategic projects

| Project | Gate | Effect |
|---|---|---|
| **Alien Origins** | First autopsy of any species | Opens the encyclopedia's Concord section |
| **Human DNA anomaly** | Veneer autopsy (*Host Frame*) | The Act 2 hint (ALIENS §2.2) |
| **Meridian evidence** | Accord Network, plus the reveal event | Leads into the Act 3 reveal mission (SPEC §3.5) |
| **Severance** | Psi implant, plus a captured Whisperer | Frees a client (ALIENS §2.2) |
| **Seed-vessel location** | **Capture: Hierarch** | Opens the Antarctic descent (SPEC §3.6) |
| **Descent kit** | Seed-vessel location | Cold-weather gear, ice-shaft breaching charges, and vessel-interior sensors. Required for the final operation |

---

## 5. Key gates

| Gate | What it requires | Why it matters | Guaranteed source |
|---|---|---|---|
| Coherent weapons | Any Act 1 autopsy | First real upgrade | Act 1 crash sites always have Whisperers or Drifters |
| Plasma weapons | Recovered plasma weapon, plus a Core | Big jump in firepower | Act 2 terror and crash missions carry them; story mission fallback |
| Web Decoder | **Capture: Cantor** | Strategic intel; psi path | A scripted Cantor appears on an Act 2–3 story mission |
| Psi implant | **Capture: Cantor**, plus psi tissue | Psi Operatives | Same as above |
| Husk Reversal | **Capture: Matron** | Saving converts | Nest missions; an optional but strongly signposted goal |
| Seed-vessel location | **Capture: Hierarch** | The endgame | Dedicated, retryable story mission (ALIENS §3.9) |

If a guaranteed source is missed, the game generates another opportunity. The cost is time, so the Bloom advances (SPEC §8.6). Losing a gate never locks the player out.

---

## 6. Pacing targets

What a typical player fields by act, on Normal:

| Act | Weapons | Armor | Air | Intel | Signature unlocks |
|---|---|---|---|---|---|
| 1 | Conventional, starting Coherent | Vest, starting Composite | Kestrel | Tracker, radar | Stun gear, first autopsies |
| 2 | Coherent, first Plasma | Composite and Sealed | Talon | Thermal, scanner, language | EMP, Implant Extraction |
| 3 | Plasma | Sealed and Powered frame | Talon and Corsair | Web Decoder, seismic | Psi implants, Suppressant, Husk Reversal |
| 4 | Plasma, Bloom-tech | Frames, Refractive or Buoyant | Corsair and Seraph | Orbital, Accord Network | Advanced implants, heavy robots |
| 5 | Best available | Best available | — | — | Descent kit |

---

## 7. Open questions

All five are decided:

1. ~~Weapon tiers~~: keep all 4 (Conventional, Coherent, Plasma, Bloom-tech).
2. ~~Bloom-tech~~: in at launch.
3. ~~Augments~~: one path per soldier (gene therapy, cybernetics, or psi implant).
4. ~~Meridian catalog~~: early T2 gear at a premium (§2.3).
5. ~~Materials~~: keep 5.
