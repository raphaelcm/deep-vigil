# Deep Vigil — Development Roadmap

**Version:** 0.1 · **Status:** Active · **Companion to:** [SPEC.md](SPEC.md) (what the game is), [ALIENS.md](ALIENS.md), [IDENTITY.md](IDENTITY.md)

This document is how the game gets built: what we prove in which order, who does what, and the contracts that let several agents work at once without colliding.

---

## 1. Goal and the one rule

**The goal is a FUN game.** Every milestone exists to answer a question about fun, using real players.

**The one rule:** the scarce resource is the creator's judgment, not code. Agents can produce code, content and simulation runs in parallel. Only the creator can say whether something is fun, whether the tone is right, and what gets cut. So:

- **The creator's time** goes to playing builds, making taste calls and cutting scope.
- **Agent time** goes to everything else.
- **Every agent hand-off is cheap to review:** a playable build or a test command, a screenshot or clip, and a short "what to try" note. A deliverable that costs an hour to review is a failed deliverable.
- **Polish waits.** Feel-and-polish items (wording, timings, overlays) go on the **feel backlog** (section 6), handled by an agent in batches and reviewed together. They are not single-threaded through the creator one by one.

## 2. The core bet

X-COM's fun is not any one mechanic. It is **attachment plus consequences across missions**: the named sergeant who survived something terrible, carried into the next mission. The tactical layer alone already tested as fun. What is untested is the loop:

> mission → soldiers persist (wounds, trauma, promotion, death) → research and funding → a harder mission

Until a player has run that loop, nobody can say whether Deep Vigil is fun. So the next big milestone is a **thin, complete campaign**, not deeper tactics.

## 3. Milestones, ordered by what each proves

Each milestone ends with a playtest. Exit criteria are what players do, not what we built.

| # | Milestone | Proves | Exit criterion |
|---|-----------|--------|----------------|
| M1 | Tactical prototype | One mission is fun | **Done.** The creator played it and called it fun |
| M2 | Playtest build | We can learn from players | Friends install it, play a mission, and send feedback; we receive replay logs and can reproduce a reported moment |
| M3 | The loop | People want "one more mission" | Playtesters finish a ~10-mission campaign and talk about specific soldiers |
| M4 | Dread | This is *this* game, not generic X-COM | Playtesters describe being afraid; panic and infestation create stories (SPEC §3.4, §6.4, §7) |
| M5 | Air war | Interception adds to the loop | Minimal interception (SPEC §8.2) earns its place, or is cut |
| M6 | Content and art pass | It holds up for hours | Players' sessions run long; tactical mechanics and UI tuned here |

M3 is deliberately ugly: about 10 missions, a handful of research items, a funding meter and an ending. One screen of strategy is enough.

### Playtest protocol (every milestone)

- Distribute through a private itch.io page (macOS and Windows builds).
- The game writes a replay log and a short session summary on mission end and on crash.
- Three questions, every time: **What was the best moment? When did you get bored? What confused you?**
- Watch what people do over what they say. A replay of a confused moment beats a paragraph about it.

## 4. Advantages to lean on

- **Deterministic headless sim.** Battles run without graphics and are reproducible from a seed and a command log. Agents can play thousands of AI-vs-AI missions and report win rates, deaths, mission length and dominant weapons. That is balance testing without the creator.
- **Replays.** `battle.command_log` already records every command. A playtester's crash or strange moment can be replayed exactly.
- **Contracts.** The sim/view split, with *reads / writes / does NOT touch* per part, is what lets workstreams run in parallel. The strategy layer can be built and tested headless alongside tactical work.

## 5. Workstreams

Three to four agents run at once, each on its own module with tests. More than that and the creator's review time becomes the limit.

### Integration rules (all workstreams)

1. Every session starts with `git fetch origin && git rebase origin/main`, and rebases again before pushing.
2. Each workstream owns the files listed for it. Touching another workstream's files needs a reason stated in the hand-off.
3. `game/tests/run_tests.sh` (the headless runner, `game/tests/run_tests.gd`) must pass before any push. New sim code comes with headless tests; a new test file is a suite listed in `SUITES` in `run_tests.gd`.
4. Push small, working increments to `main`. No long-lived branches.
5. The hand-off is: what to try (one command or a build), a screenshot or clip if visual, what was decided and why, and open questions for the creator.
6. If the brief's framing is wrong, stop and report: what you didn't build, why, two or three alternative framings, and a recommendation. That is a successful outcome.

### Shared contract: `MissionResult`

The boundary between a battle and the campaign. W-Soldiers produces it from a finished battle; W-Strategy consumes it. Neither depends on the other's internals.

```gdscript
# Dictionary returned by battle.mission_result() once battle.winner != -1 ({} before that)
{
  "outcome": "victory" | "evacuated" | "defeat",
                                             # victory: no alien left on the map
                                             # evacuated: the dropship took off with at least one soldier aboard (a lost field)
                                             # defeat: every soldier dead
  "turns": int,
  "soldiers": [                              # one entry per soldier deployed
    { "roster_id": int,                      # -1 for the default squad (Battle.new(seed) without a squad)
      "alive": bool, "hp_start": int, "hp_end": int,
      "kills": int,                          # enemies killed by shots, strays or grenades
      "shots": int, "hits": int,             # resolved shots incl. reaction fire; hits include grazes on the intended target
      "killed_by": String,                   # kind of the killer ("whisperer", "rattler", "soldier" = friendly fire); "" if alive
      "extracted": bool,                     # aboard the dropship when it took off (alive); false on a victory or defeat
      "left_behind": bool }                  # outside the dropship when it took off: captured, effectively dead (alive false, killed_by "left_behind"). Show as "captured"
  ],
  "aliens_killed": { "<kind>": int },        # e.g. {"whisperer": 3, "rattler": 1}
  "recovered": [ "<kind>_corpse" ],          # won field: one per dead alien; evacuated: only those lying inside the dropship; defeat: []. Item ids are "<kind>_corpse" for now
  "aliens": [ "<kind>" ],                    # the aliens the battle spawned, in spawn order (its alien input, or the default six)
}
```

`recovered` is the one statement of what came off the field, on any outcome (an evacuation brings home the corpses inside the dropship). The campaign adds the site's own salvage (by incident type, on a win only) and treats `aliens_killed` as statistics only. (Until 2026-12-13 the campaign also made a corpse per kind from `aliens_killed`, so every corpse counted twice.)

Battle input, symmetrically: `Battle.new(seed, setup_units, squad)` where `squad` is an optional array of **combat records** from `roster.squad_for(ids)`: `{roster_id, name, role, weapon, max_hp, aim, mobility, reactions}`. The battle reads only those fields and never sees the roster; at most 4 records (the map has 4 Vigil spawns). Without a squad the battle spawns its default squad exactly as before. `battle.squad_records` holds a copy of the squad given (`[]` for the default squad) so a replay header can record it; a replay of a roster battle must pass it back as `Battle.new(seed, true, header.squad)` (`replay.gd` still calls `Battle.new(seed)`: W-Playtest).

**Evac (2026-12-13, creator's model).** The squad lands in a Vigil craft; its inside is an evac zone. Extraction is the craft taking off: `battle.take_off()` (`can_take_off()` to ask: Vigil's turn, at least one soldier aboard; it costs no pips, it is the craft's act). It ends the mission at once: soldiers inside are extracted (`u.extracted`), soldiers outside are left behind and captured, which is effectively dead (`u.left_behind`, `alive` false; a rescue mission may come later and would key on `left_behind`), alien corpses inside come home. `battle.is_aboard(u)` says who would go. Zones are data in `battle.evac_zones`: `{id, kind, tiles, open}`. Today one zone: id `"dropship"`, kind `"craft"`, the tiles around the spawns, always open, derived from the seed (no RNG drawn), so replay headers don't carry it. Later: a `"rope"` kind (a hovering ship pulls soldiers up one at a time; only those pulled up, and what they carry, get out; a soldier pulled up early gets no victory XP if the rest win: creator), a craft that lands somewhere distant, or a zone to clear first (`open` false until then). If a mission spec ever picks zones, they become a battle input and ride in the replay header like `squad`. Consumers today: the roster treats an extracted soldier as a survivor (survival XP, wounds, fatigue; no victory XP on an evacuation) and a left-behind one as dead; the campaign treats `"evacuated"` as a lost mission (its per-death confidence penalty already rewards getting people out). W-Campaign UI: show "EVACUATED", not "DEFEAT"; say who got out and who was captured.

**Alien input (W-Balance, 2026-12-13).** `Battle.new(seed, setup_units, squad, aliens)`: `aliens` is an optional array of alien kinds (`"whisperer"`, `"rattler"`), spawned in order on the map's alien spawn points (at most 8). Empty spawns `Battle.DEFAULT_ALIENS`, the same six as before, so every existing caller and replay is unchanged; the input draws no RNG, so the map and squad of a seed do not depend on it. `battle.alien_kinds` holds a copy of the input (`[]` for the default); replay headers record it as `"aliens"` and `replay.gd` passes it back. `MissionResult.aliens` echoes what was spawned. The battle knows nothing of tiers: **what a campaign tier means is not decided.** Measurements (`tools/balance.gd`) say alien count is the lever that moves risk most (see the W-Balance hand-off), but which count per tier is a difficulty target, so it is the creator's call (§7). Until then `campaign.launch()`'s tier changes nothing in battle; whoever wires the choice in passes the kinds as the fourth argument (the game flow builds battles in `view/game.gd` and `view/main.gd`). Fields may be added; existing fields don't change meaning without updating this section.

### Shared contract: the roster's public API (`game/sim/roster.gd`)

The campaign owns the clock and chooses missions; the roster owns soldiers. Neither reaches into the other. The campaign (or the game flow above it) calls:

| Call | Reads | Writes | Does NOT touch |
|---|---|---|---|
| `Roster.new(seed, starting_size = 8)` | seed | a starting roster | — |
| `available()` / `can_deploy(s)` | records | — | — |
| `squad_for(ids)` | records | combat records for `Battle.new` | the records themselves |
| `apply_mission_result(result)` | a `MissionResult` | deaths, wounds, fatigue, XP, promotions; returns story events `{type: death\|wound\|promotion\|callsign, id, ...}` | funding, threat, research (the campaign reads the same `MissionResult` for those) |
| `advance_days(n)` | days passing | wound recovery, fatigue recovery | the clock itself (the campaign calls this when its clock moves) |
| `recruit(cls = "")` | — | a new record | recruit pools and costs (campaign decides when and how many) |
| `memorial()`, `active()`, `display_name(s)`, `to_data()` / `Roster.from_data(d)` | records | — | — |

Soldier records are plain JSON-safe Dictionaries; their field list is the docblock at the top of `roster.gd`. `Roster.from_data` puts the int fields back to ints after JSON, so a reloaded record is the same record.

### Shared contract: the campaign flow (`game/sim/campaign_flow.gd`)

campaign.gd, roster.gd and a battle never call each other. Something has to: apply one MissionResult to both, pass the campaign's time to the roster, turn a recruit purchase into a soldier, turn research into what soldiers carry. That is `CampaignFlow`, a headless sim module (so the loop is testable without a window), and the screens only call it.

| Part | Reads | Writes | Does NOT touch |
|---|---|---|---|
| `sim/campaign_flow.gd` | player verbs; a finished battle's MissionResult | through public APIs only: `campaign.launch/resolve/end_week/purchase/set_research`, `roster.squad_for/apply_mission_result/advance_days/recruit`; its own `pending` (the launched battle's setup) and `chronicle` (soldier story lines); save files | campaign or roster internals, battle rules, the view. It builds the battle setup but never runs a battle |
| `view/game.gd` (+ `strategy_screen.gd`, `roster_screen.gd`, `campaign_ui.gd`) | player input; the flow (read-only); the tactical view's `mission_over` | flow verbs; `user://campaign/save.json` after every change; `battle` (the running battle or null) for the Playtest recorder | campaign/roster internals, battle rules, the tactical view's internals |
| `view/main.gd` campaign hook | `mission` = `{seed, squad, name, region_name}`, set before the node enters the tree | emits `mission_over(battle.mission_result())` at game over instead of opening the playtest end screen | anything when `mission` is empty: single missions play exactly as before |

The verbs: `launch(incident_id, squad_ids)` → `{incident_id, type, name, region, difficulty, seed, squad_ids, squad}` (build the battle with `Battle.new(seed, true, squad)`); `finish(result)` → roster events then campaign events, each with `text`; `end_week()` (passes 7 days to the roster); `recruit()`; `hire_scientist()`; `set_research(id)`; `launch_blocker()` says why the dropship can't fly; `to_data()` / `from_data()` / `save()` / `load_file()`.

- **Loadout.** Research flags become battle stats at launch, on the combat records, never on the soldier's own record: `composite_armor` adds `ARMOR_HP` (2) max HP. `coherent_rifle` does nothing yet: the battle has no such weapon (`battle.gd` WEAPONS is W-Balance/W-Content's). The research screen says so next to it. Intel flags (`intel_whisperer`, `intel_rattler`) show as the research's text only.
- **One battle at a time.** While `pending` is set the week cannot end. A game closed mid-battle reloads with `pending` and flies the same battle again from the drop (same seed, same squad).
- **Persistence.** `campaign.gd` gained `to_data()` / `from_data()` (plain data, no behaviour change); a test saves and reloads a campaign at every step of a real-battle loop and checks it tells the same story.
- **Difficulty** is shown on incidents as a tier but still not a battle input (see above).

### Wave 1

#### W-Playtest: the playtest kit (M2)

- **Goal:** a friend can install the game, play a mission, and send us something useful.
- **Scope:** Godot export presets for macOS and Windows; a mission-end summary screen (who lived, who died, kills, turns, "play again with a new map"); writing the replay log and session summary to `user://` at mission end and on crash, plus a way for the player to find and send it; a replay loader that rebuilds a battle from a log for debugging; written instructions for the creator to set up a private itch.io page and upload with `butler`.
- **Owns:** `game/export_presets.cfg`, new `game/view/` scenes for the end screen and the game-over hook that opens it in `game/view/main.gd`, a new `game/sim/replay.gd`, `docs/PLAYTEST.md`.
- **Does NOT touch:** battle rules, AI, roster or campaign code. It must not create accounts or upload anything; the creator does that.
- **Hand-off:** export commands that produce both builds, a screenshot of the end screen, and a demonstrated round trip: play, save log, replay the log to the same final state.

#### W-Soldiers: persistence and progression (M3)

- **Goal:** soldiers outlive missions. Wounds, XP, promotion and death carry across, per SPEC §6.
- **Scope:** a roster (`game/sim/roster.gd`) of soldier records: identity, class, stats, XP, rank, wound recovery, fatigue, death. A mapping from roster records to battle units and back. Producing `MissionResult` from a finished battle. Headless tests that run several battles in a row with one roster and check that the consequences persist. Trauma is designed in the data but its effects can wait for M4.
- **Owns:** `game/sim/roster.gd`, `game/sim/unit.gd` additions, the squad-input and `mission_result()` parts of `game/sim/battle.gd`, roster tests.
- **Does NOT touch:** the view, campaign or strategy code, or combat rules beyond tracking the stats `MissionResult` needs.
- **Hand-off:** a test command that runs a short chain of battles and prints the roster after each one.

#### W-Strategy: a headless strategy layer (M3)

- **Goal:** the thinnest campaign that makes the loop real, per SPEC §8, built and tested without graphics.
- **Scope:** `game/sim/campaign.gd`: a clock that advances in steps; regions with threat; missions that appear and expire; a small research tree as data (5–8 items, some unlocked by `recovered` items); funding that reacts to outcomes and threat (SPEC §8.5); one escalation clock (SPEC §8.6); a win and a loss condition. It consumes `MissionResult` and treats the roster as opaque. Tests use hand-built `MissionResult` fakes. A headless "campaign runner" that plays a whole campaign with scripted decisions and random mission outcomes, to show the arc and tune the numbers.
- **Owns:** `game/sim/campaign.gd`, campaign data files, campaign tests.
- **Does NOT touch:** battle, roster or view code.
- **Hand-off:** a command that runs a full campaign headless and prints the month-by-month story (funding, threat, research, outcome), plus the numbers it was tuned to and why.

#### W-Art: art-direction exploration (decision for the creator)

- **Goal:** the creator picks a visual direction that a solo creator plus agents can produce consistently, that fits SPEC §9, and that hides limited detail well.
- **Scope:** three distinct directions, each rendered as a separate Godot scene of the same small map section with a soldier, a Whisperer, a Rattler, walls and cover. Candidates to consider: dark low-poly with strong light and fog; a motion-tracker / phosphor overlay look; a third the agent proposes. For each: screenshots, what producing 30 more assets in that style would take, which free or cheap asset sources fit (e.g. Kenney, CC0) with their licences, and how readable cover and units stay. Note the trade-offs of AI-generated art (consistency, player reception, Steam disclosure) without deciding it.
- **Owns:** a new `game/art_lab/` folder and `docs/ART_DIRECTION.md`.
- **Does NOT touch:** the game's view or sim code.
- **Hand-off:** three screenshots side by side and a one-page comparison with a recommendation. The creator decides.

### Later waves (start when wave 1 lands)

- **W-Campaign UI:** the one strategy screen and the roster screen over W-Strategy and W-Soldiers (M3). **Landed 2026-12-13:** the game opens on a title screen (Continue / New campaign / Single mission); the loop runs week → incident → squad → battle → debrief → week report → … → the Descent → ending, saved after every step. Owns `sim/campaign_flow.gd`, `view/game.gd`, `view/game.tscn` (the main scene), `view/strategy_screen.gd`, `view/roster_screen.gd`, `view/campaign_ui.gd`, `tests/test_campaign_flow.gd`, and the `mission` hook in `view/main.gd`.
- **W-Balance:** an AI-vs-AI harness running thousands of missions and campaigns, reporting balance numbers on every push (M3 onward).
- **W-Dread:** panic, mind effects, infestation, motion tracker, darkness and the dread-screen art (M4). The tracker follows the decision in [ART_DIRECTION.md](ART_DIRECTION.md): simple, single-colour, sweep and blips, original design.
- **W-Content:** more aliens, weapons, maps and research, as data where possible.
- **W-Story:** the opening, a few turning points and the endings (SPEC §3). Agents draft; the creator curates.
- **W-Feel:** works through the feel backlog in batches.

## 6. Feel backlog

Polish items noticed in play. Batched, not single-threaded.

- Action pips are still unclear to the creator (revisit after playtest feedback).
- Overwatch: the always-on orange "blocker" lines were cut 2026-12-13 (creator: confusing). The held-shot beams and banner, shown only when a soldier actually holds fire, stay.
- Pacing: playback was too fast (creator, 2026-12-13). All beats now run through `PACE` in `view/main.gd`; slowed once. Re-check in play.
- Destructible terrain (creator, 2026-12-13): **materials** (a wooden fence and a concrete wall shouldn't behave the same) and **visible damage** (cover should look damaged before it gives way). Today, walls and objects have fixed hit points by low/full type only, and look whole until they vanish (`sim/tac_map.gd`, weapon `terrain` damage in `sim/battle.gd`).
- Crouching (creator, 2026-12-13): crouched soldiers are smaller targets and get more protection from cover, even partial cover. A standing soldier can shoot over a crouching one. Crouching soldiers also gain an aim bonus. (Today there are no stances; squadmates in the line of fire block overwatch and risk friendly fire.)
- Evac variants (creator idea, not critical path): start zone doubles as evac (**built 2026-12-13** as the landed dropship); a distant evac zone to reach; an evac zone the squad must clear or create. `battle.evac_zones` is data so these slot in.
- Evac look (creator, 2026-12-13): the painted yellow EVAC pad is fine for now; eventually the zone should be a ship the soldiers can enter and exit (W-Content / art).
- Tight squads block a lot of overwatch: is the 8-tile stray overshoot too punishing?
- Synthesized sounds need a listening pass (levels, harshness).
- **Sound direction (creator, 2026-12-14), in their words:** "the sounds need to be more gritty, dirty, analog. For example, the scanner should be more like a click-pulse rather than a beep. Soldier and alien sounds must sound organic (thought aliens should be an otherworldly kind of organic)." Not started.
- Windows (creator playtest, 2026-12-14): "there are map elements that look like windows. I fired through one and it didn't break. That was weird." Fixed 2026-12-14: windows were low cover, so rounds passed over them. Now any round through a window shatters the pane, hit or miss, and the sill stays as low cover.
- Dread screen is plain black; needs art (W-Dread).
- Campaign: incidents show a tier that changes nothing in battle until difficulty is a battle input.
- Campaign: the debrief and week report are lists of sentences. Creator, 2026-12-13: fine for now, may improve later.

## 7. Decisions only the creator makes

- Art direction (from W-Art). **Decided 2026-12-13: A, Floodlight** (see [ART_DIRECTION.md](ART_DIRECTION.md)).
- **Decided 2026-12-13, first campaign scope:**
  - Interception, interceptor building and base building stay out of the first campaign; they come back with the air war (M5).
  - The campaign moves in weekly turns, not a real-time globe.
  - Missions get an evac zone: survivors can be pulled out, so a lost mission need not be a wipe (SPEC §5.7). One evac type first (the start zone); variants are in the feel backlog.
  - **Evac is a landed craft** (creator, 2026-12-13): extraction is the craft taking off; whatever and whoever is inside goes, everyone outside is left behind. Corpses inside the craft come home.
  - **Left behind = captured** (creator, 2026-12-13): effectively dead. A mission to rescue a captured soldier may come later. A "rope" extraction (soldiers pulled up one by one) may come later; a soldier who leaves that way before the rest win gets no victory XP.
  - The Descent stays one shot, with a clear warning before launch, and the player chooses when to go.
  - Soldiers are called by callsign, or by surname until one is earned; the full "Surname "Callsign"" only as a header on a soldier's detail card. A callsign is never reused, not even a dead soldier's (when all are taken, a promoted soldier keeps the surname).
  - A soldier left behind at take-off is **captured**, effectively dead; a rescue mission may come later. Campaign screens say "Captured" (MissionResult is unchanged: `killed_by` "left_behind").
  - No outside playtesters yet: build much more first.
- Tone and how far the horror goes, within SPEC §3.4.
- Difficulty targets. **Creator direction 2026-12-13, in their words:** "The fun is in the balance. There needs to be real risk. And rookies will run more risk than experienced soldiers. It shouldn't be common for all rookies to die. Nor should it be common for no rookies to die." Exact numbers are still the creator's call, from balance data.
  - **Creator, 2026-12-13, on how difficulty grows:** "Quantity of aliens is ONE lever for difficulty, not the only one." Missions with the same number of aliens can get harder by mixing in more challenging breeds. Down the road, maybe "veteran" and "elite" versions of each breed. Every mission should threaten soldiers, veterans included. Priority: chosen for this iteration (2026-12-13).
  - **Creator playtest, 2026-12-14:** "with 4 veteran soldiers, the tactical encounter with aliens including a Bulwark was very easy. However, I don't think we should do more tuning of difficulty yet."
  - **Creator, 2026-12-13: the first new breed is the Bulwark** (ALIENS.md §3.3), chosen from Bulwark, Drifter and Drone.
  - "Tier" is an internal label (from W-Strategy). It was never meant for players. Players should judge the danger from what Vigil knows, in story terms. (Done 2026-12-13: the campaign screens show a story report instead; the tier is behind the creator key, F9.)
- **Creator, 2026-12-13, on loadouts** (not critical path yet): "soldier loadouts are a really fun and important part of the game." A loadout is: a primary weapon; a secondary weapon (sidearm or melee); throwable items (grenades, flares, possibly other things); armour. Storage holds three kinds of items: Earth tech (bought or built), recovered alien items, and Earth-alien tech (researched items Vigil produces).
- **Creator, 2026-12-13, on what players see** (about the incident card's Tier, exact confidence and Bloom changes, and salvage): "This level of detail is fine for my own playtesting, but should never be shown to actual players." The exact numbers stay available for the creator's playtests only. **Decided 2026-12-13:** players see a short **story report** in words: vague when Vigil knows little, sharper as research grows. Exact numbers stay behind a creator-only key. (Built 2026-12-13: wording in `game/view/campaign_words.gd`, key F9. Until the campaign states which breeds an incident has, the report words the danger from the tier; once an incident carries an `aliens` list, the report counts them and names studied breeds, and witnesses describe the rest.)
- **Creator, 2026-12-13: this iteration** is plain words on the campaign screens, alien breeds (the Bulwark), crouching, and terrain materials with visible damage, all before the next build.
- What gets cut when something is late or not fun.
- Whether a milestone's exit criterion was met.
