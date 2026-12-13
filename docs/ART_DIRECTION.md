# Deep Vigil — Art Direction Options

**Version:** 0.2 · **Status:** Decided: A (Floodlight), 2026-12-13 · **Workstream:** W-Art ([ROADMAP §5](ROADMAP.md#5-workstreams)) · **Sources:** [SPEC §9–10](SPEC.md#9-aesthetic-direction), [IDENTITY §8](IDENTITY.md), [ALIENS §1](ALIENS.md)

**The question:** which visual direction can one creator plus agents sustain across dozens of assets, while it fits the horror tone, keeps cover and units readable from the isometric camera, and runs smoothly on an M3 with 8 GB?

## Decision (creator, 2026-12-13)

**The world look is A, Floodlight:** a dark, lit 3D world. All world art from here on is built to section 3's rules: flat-coloured low-poly, light carries the mood, own units always lit.

**B Phosphor is not the tracker look.** If soldiers get a motion tracker or scanner for sensing unseen aliens, it should be simpler than B, in the spirit of the classic film-era handheld tracker the creator shared as reference: a small dedicated screen with:
- a single-colour display
- a sweep wedge fanning out from the carrier
- a few concentric range arcs
- soft, blurred blips that fade between pings
- one large number showing the distance to the nearest contact
- an audible ping

That is a description of qualities, not a spec, and the design must be original: no copying of the film prop's layout, labels or markings. Whether the hidden-movement screen borrows this tracker look is open.

## In the game (2026-12-13)

Floodlight now drives the tactical view: `game/view/look/floodlight.gd`, with its contract in its header. The lab's look carried over, with these choices where mood and readability collided. Readability won each time:

| Lab element | In the game | Why |
|---|---|---|
| Helmet torch cone ("the cone *is* what they see") | **Dropped** | Units have no facing and vision is all-round line of sight. A cone would teach a rule the game doesn't have. |
| Remembered areas: desaturated, dim, but still lit | **Unlit**: flat, cold, dim, whatever lamps are near | A lamp must never make old information look current. Fog of war is a material state, not lighting. |
| Mist over everything | Mist **only over tiles the squad sees now**, drawn under the move overlay | Keeps the void void, and never veils move bands. |
| Filmic tonemap, -15% saturation | **Linear, exposure 1, no grading** | Grading also changed the overlays' colours (move bands, rings, labels). Brightness moved into the lights. |
| Metallic trims | Matte | With nothing to reflect, metal tops read as holes. |
| Sodium and emergency lamps placed by hand | Placed from the map (full walls, spaced out); a lamp dies with its wall | No lamp data in the sim; same seed, same lighting. |
| Suit lamps, hazard stripes on half cover | Kept as-is | These are the readability rules that make the dark work. (The mockup's alien glow was dropped; see the next section.) |

Placeholder bodies (capsules, a box) stay. Frame time on the M3: GPU about 1.4–1.8 ms per frame (gray-box: 0.7 ms).

**Creator feedback on the in-game look (2026-12-13):**
- Brightness is about right; keep tuning as content arrives.
- Hazard stripes on all half cover are fine for now. Environments should become more realistic later.
- Soldier light: fine for now. When soldier and equipment models are fleshed out, mount the light on the **weapon**, not the head (a head lamp makes the head a target).
- Move-band styling on the dark floor (the amber 3rd/4th pip bands dominate): deferred.
- Hidden-movement screen: chose the full-screen tracker scope (mockup A, `game/art_lab/dread_tracker.tscn`). Now in the game: `game/view/look/tracker_screen.gd`.
- **Aliens do not glow.** Glow makes them too easy to see. The creator's only opening (2026-12-13): *maybe* one alien type *could* glow, as a disadvantage traded for some other advantage. That is a possibility to weigh in alien design, not a plan. In the game, role colours are matte paint and aliens cast no light. ALIENS.md and SPEC §9 were updated to match.
- **Lighting should be natural to the mission**, not placed by rule. Day outdoors: daylight. Night, urban: city lights. Night, rural: little or no light, so soldiers carry and throw flares. Indoors: lit only if it makes sense (a landed, powered alien craft is lit; a shot-down one is not). The automatic wall lamps are a stand-in until maps carry this.

---

**Original recommendation (before the decision):** **A (Floodlight)** for the world. Use **B (Phosphor)** as the tracker and hidden-movement view, which SPEC §9 already calls for. Keep **C (Dither)** in reserve: it is a filter you can switch on later if mixed-source assets stop matching. Section 6 explains why. The decision is yours.

---

## 1. What was built, and the framing check

`game/art_lab/` has three Godot scenes of **the same map section**: a loading bay with a partition wall and door, a broken south wall, low walls and crates (half cover), a cargo container (full cover), a sodium lamp and a dead emergency lamp. It holds one soldier crouched behind a low wall, a Whisperer by a crate and a Rattler coming out of the dark, plus fog of war (visible, remembered and unexplored). Run instructions are in [game/art_lab/README.md](../game/art_lab/README.md).

**Every direction renders identical geometry**, built from primitives in code (`lab_base.gd`). A direction only changes materials, lights, environment and post-processing. So the comparison is about the style and its production pipeline, not about which mockup got more modelling.

**Is "three mockups" the right way to decide?** Mostly yes. Art direction is a taste call, and taste needs pictures. Two caveats change how to read the result:

1. **The three are not three equal alternatives.** B is also a *presentation mode* that the game needs whatever you pick: the motion tracker, hidden movement, and the dread screen (SPEC §9; ROADMAP feel backlog). C is mostly an *output stage* (a filter over a lit scene), so it can be added late with little rework. The real choice is the world look: **A or B**.
2. **Mockups from primitives favour B and C.** Neither needs better models than the mockup's. A will need more model and animation work than the mockup shows (see the cost per asset in each section).

---

## 2. The three side by side

Close zoom (camera size 11):

![Three directions side by side, close zoom](../game/art_lab/shots/side_by_side.jpg)

At the game's default zoom (camera size 20), which is where readability matters:

![Three directions side by side, game zoom](../game/art_lab/shots/side_by_side_game_zoom.jpg)

Left to right: A Floodlight, B Phosphor, C Dither.

---

## 3. Direction A — Floodlight (dark low-poly, light does the work)

![A, close](../game/art_lab/shots/floodlight_close.jpg)

**The look:** flat-coloured low-poly with no textures and no UVs. Wet-black aliens with clearcoat. Sodium lamps, a dead red emergency lamp, the soldier's helmet torch (the cone *is* what they see), the aliens' own bioluminescence, drifting ground mist. Remembered areas are desaturated and dim; unexplored areas are void. This is SPEC §9 almost literally: "strong, simple materials. Lighting carries the mood."

**Horror fit: strongest.** Darkness is real darkness, and the aliens announce themselves by their own light. A cyan crest seen across a dark room does the *Attack the Block* silhouette-plus-glow job described in ALIENS §1.5.

**Readability.**
- *Cover:* good. Half cover has hazard-striped caps, full walls have a trim line. Height and the stripe read even in the dark.
- *Units:* soldiers need a **suit lamp** (a small warm light on every soldier, always on). Without it, the first render lost the soldier in shadow. Aliens read by their glow and silhouette. At game zoom, the Rattler is a violet speck with legs and the Whisperer a cyan dot on a hunched shape: distinct, but small.
- *Risk:* darkness and readability fight each other. This direction needs lighting rules: own units always lit; a cold fill on everything the squad can see; nothing important lit only by mood lights. The mockup applies these rules, and they work, but they must be kept up.

**What 30 more assets would take.**
- *Props and architecture (most of the 30):* agents can build them from primitives in code, as here, or by scripting Blender. Each one is a few boxes and cylinders plus a palette material. There are no textures to paint, so consistency comes almost free: one palette, one roughness range, emissive accents in the faction colours. The creator reviews a screenshot.
- *Characters:* the expensive part. The mockup's soldier, Whisperer and Rattler are static. Animating them needs either procedural animation (limb IK in code: works for the Rattler's legs and the Whisperer's twitching, and is weaker for soldiers) or rigged models with Mixamo-style humanoid clips for soldiers. Every new alien is a new rig problem.
- *Lighting* is per map piece, not per asset: placing lamps is part of map generation.

**Fitting sources.**

| Source | What | Licence | Fit |
|---|---|---|---|
| Kenney (kenney.nl) sci-fi and space kits | Low-poly props, modular rooms | CC0 | Good: flat colours, re-material to our palette |
| Quaternius (quaternius.com) | Low-poly sci-fi modular packs, rigged and animated characters | CC0 | Good: rigged humanoids could become soldier bases |
| KayKit (Kay Lousberg) | Stylized low-poly kits | CC0 for the free packs; paid packs on itch.io | Fair: chunkier and cuter than our tone; re-material |
| Poly Pizza (poly.pizza) | Aggregator of low-poly models | Mixed CC0 / CC-BY, per model | Case by case; CC-BY needs credits |
| Mixamo (Adobe) | Humanoid rigging and animation clips | Free; royalty-free use in games, no redistributing the raw files | Soldier animations |
| Synty POLYGON Sci-Fi packs | Large consistent low-poly sci-fi sets | Paid; commercial EULA, no redistribution | Fast but very recognisable: the game would look like many others |

Licences are as stated by each source when this was written. **Read the licence file in each pack before use.** Nothing was downloaded.

**Performance:** the most expensive of the three. It is still well inside budget (section 7). Shadowed spot and omni lights are the cost driver: the full-map test had six torches plus six lamps, all with shadows.

---

## 4. Direction B — Phosphor (the console draws the battlefield)

![B, close](../game/art_lab/shots/phosphor_close.jpg)

**The look:** solids are black and occlude what's behind them (hidden lines removed). Architecture is drawn as glowing vector edges; units as outlined silhouettes. There are tracker range rings, a sparse corner-tick grid, scanlines, bloom and grain. Colour carries meaning only: green for Vigil and terrain, cyan for the Whisperer, violet for the Rattler, amber for danger. Half cover gets an **X on its faces**, so it can never be mistaken for a wall.

**Horror fit: specific, not visceral.** It is the dread of the motion tracker: you see *contacts*, not creatures. That is powerful in short doses (hidden movement, the tracker, the dread screen). As the whole world look, it gives up what ALIENS.md relies on: wet black skin, iridescence, the creature itself. It also drops most of SPEC §9's "used-future industrial" look (hazard stripes, stencils, decals).

**Readability: best of the three, especially at game zoom.** Every cover piece has a crisp edge, and the colour code is unambiguous. The middle image of the game-zoom side-by-side is the only one where every element still reads at a glance.

**What 30 more assets would take: least of the three.** An asset is its silhouette. The same primitive models get edges and outlines automatically (`dir_phosphor.gd` decorates any box). There are no materials, textures or lighting to design. Animation can be procedural and crude, because vector jitter hides it. The cost moves to design discipline: every new alien needs a distinct *outline*, because that is all the player sees.

**Fitting sources:** almost none needed, and that is the point. Hershey vector fonts (public domain) suit console text. OFL monospace fonts per IDENTITY §8.

**Performance:** cheap on the GPU (no lighting, no shadows). The mockup issues about 5,500 draw calls, because every edge is its own mesh. A real version would merge each prop's edges into one mesh or draw them in a shader. That is routine work, but it has to be done before the full game.

---

## 5. Direction C — Dither (low resolution, fixed palette)

![C, close](../game/art_lab/shots/dither_close.jpg)

**The look:** the same lit low-poly scene as A, rendered at one third of the resolution, then forced through a fixed 16-colour palette built from SPEC §9 and IDENTITY §8 (olive, gunmetal, bone, sodium, warning yellow, cyan, violet) with 4×4 ordered dithering. Gradients and darkness turn into dither texture. The look is retro horror.

**Horror fit: good, with a retro register.** The crawling dither in the dark is unsettling, and crude models look intentional. The trade-off is that it signals "retro indie" to players, which is a genre position as much as a style.

**Readability: the weakest at game zoom.** At camera size 20, units are a few pixels tall. The Rattler's thin legs disappear at one third resolution (visible in the close shot: it reads as a violet blob). Every model would need chunky, exaggerated silhouettes: limbs at least two low-res pixels thick at the default zoom. The palette also merges similar colours. Warning yellow drifted toward sodium orange under the lamp, so faction and danger colours need their own palette slots, kept well apart.

**What 30 more assets would take: low, and the most forgiving of mixed sources.** The output stage makes everything match. A CC0 prop, an agent-built primitive, a textured model and an AI-made texture all come out in the same 16 colours at the same pixel size. Crude geometry and stepped, low-frame-rate animation look deliberate. The constraint is silhouette thickness, not detail.

**Fitting sources:** everything listed for A, plus textured CC0 sets: ambientCG and Poly Haven (CC0 textures). Their detail survives as dither noise instead of clashing. Lospec hosts palettes made by artists, under each author's terms; ours is custom.

**Performance:** the cheapest. The 3D pass renders roughly a ninth of the pixels (one third in each direction). One extra full-screen pass does the palette work.

**Key property: it is reversible.** C is a SubViewport and one shader. You can switch it on or off at any point in development, over A's scene, with almost no rework. That is why it is a fallback, not a decision you have to make now.

---

## 6. Comparison and recommendation

| | A Floodlight | B Phosphor | C Dither |
|---|---|---|---|
| Matches SPEC §9 | Closely | Only the UI parts | Palette yes, "chunky low-poly" partly |
| Horror | Strongest, visceral | Tracker dread, abstract | Strong, retro register |
| Cover readability | Good, with lighting rules | Best | Fair |
| Unit readability at game zoom | Good (glow and suit lamps) | Best | Weakest (needs chunky silhouettes) |
| Cost per new prop | Low (no textures) | Lowest | Low |
| Cost per new creature | High (rig and animation) | Low (outline only) | Medium (stepped animation is fine) |
| Tolerates mixed-source assets | Moderate (re-material everything) | n/a (draws its own) | Best |
| GPU cost, full map, 1080p | Highest, ~4–6 ms | Low, ~2.5 ms | Lowest, ~1–2 ms |
| Can be changed later | Hard (it is the world) | Hard as the world; easy as a mode | Easy (a filter) |

**Recommendation: A as the world, B as the tracker and hidden-movement mode, and C in reserve.**

- **A** is the only direction that delivers SPEC §9 and ALIENS.md's creature-first horror as written. Its production pipeline (flat-coloured low-poly, no textures) is the most agent-friendly *3D* pipeline there is, and CC0 low-poly kits match it directly. The cost to plan for is creature animation, not props.
- **B** is needed anyway: the motion tracker, hidden movement and dread screen (W-Dread) can reuse `dir_phosphor.gd`'s edges, outlines and CRT pass as-is. Using it as the *world* look would cost the creatures.
- **C** is insurance. If assets from different sources start to clash, or creature models come out too crude, turn the filter on. Nothing else has to change.

**If you disagree, the strongest alternative is B as the world.** It is the cheapest to produce, the most readable and the most distinctive. You give up the visceral creature horror and most of the industrial look.

**What would change this recommendation:** a playtest where players can't tell cover apart in A's darkness, or a first animated creature in A that costs far more than expected. Either is cheap to test next: ask W-Art for one animated Rattler in A.

---

## 7. Performance (measured on the reference machine)

Apple M3, 8 GB, Godot 4.8 Metal, **Forward Mobile**. 1920×1080 window, vsync off. The section is tiled to 28×30 (the game's 30×30 map), with six soldiers, six lit lamps, twelve aliens and the camera swaying. 600 frames per run. Command: `game/art_lab/capture.sh`.

| Direction | GPU time per frame | Render-thread CPU | Draw calls | Video memory |
|---|---|---|---|---|
| A Floodlight | 4.1–6.1 ms | 0.7–2.1 ms | ~740 | ~350 MB |
| B Phosphor | 2.5–2.6 ms | 1.8–2.6 ms | ~5,550 (unmerged edges) | ~260–400 MB |
| C Dither | 1.1–2.0 ms | 0.6–1.4 ms | ~730 | ~220 MB |

The budget is 16.7 ms (60 fps) and at most 2 GB of memory (SPEC §10.1). **All three directions fit with large headroom.** The ranges come from two runs; other Godot sessions were running on the same machine, so treat the numbers as indicative. These are mockup-level models: real assets will cost more, which matters most for A.

Mobile renderer limits that shaped the mockups: no SSAO, SSR, SDFGI or volumetric fog (hence mist as lit translucent sheets). Each mesh is lit by at most 8 omni and 8 spot lights. Glow, fog, shadows and screen-reading canvas shaders all work.

---

## 8. AI-generated art: the trade-offs (not decided here)

- **Consistency.** Image models drift across a set: proportions, palette, line weight and lighting all vary from one generation to the next. Style can be locked with reference images or fine-tuning, but checking that is the creator's review time, the scarcest resource (ROADMAP §1). Text-to-3D models currently produce messy topology, inconsistent scale and no usable rigs. The models still need cleanup before they would fit A.
- **Where it fits each direction.** A: concept art, decals, stencils, portrait and encyclopedia art (low risk, 2D). B: hardly needed. C: the best fit, because the palette filter hides generation artifacts and the inconsistencies between generations.
- **Player reception.** A vocal share of players and reviewers reacts negatively to AI-generated art, and indie horror audiences are often among them. A disclosure on the store page is visible before purchase.
- **Steam disclosure.** Steam's content survey asks developers to disclose AI-generated content: content generated during development versus content generated live in the game. The disclosure appears on the store page. Check the current Steamworks rules before submitting, because they have changed more than once.
- **Ownership.** In the US, purely AI-generated material gets little or no copyright protection, and the provenance of training data is an open dispute. This limits how well the game's look can be protected, and how comfortable some players and partners will be with it.

---

## 9. Open questions for the creator

1. **World look:** A (recommended) or B?
2. **If A:** may W-Art build one animated creature (the Rattler, with procedural legs) next, to measure the real cost of creature animation before committing?
3. **Asset sources:** may agents download CC0 packs (Kenney, Quaternius) to test re-materialing to our palette? Each download needs your yes.
4. **AI-generated art:** allowed at all, and if so, where (concept art only? textures? nothing that ships)?
