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
3. `game/tests/run_tests.gd` must pass before any push. New sim code comes with headless tests.
4. Push small, working increments to `main`. No long-lived branches.
5. The hand-off is: what to try (one command or a build), a screenshot or clip if visual, what was decided and why, and open questions for the creator.
6. If the brief's framing is wrong, stop and report: what you didn't build, why, two or three alternative framings, and a recommendation. That is a successful outcome.

### Shared contract: `MissionResult`

The boundary between a battle and the campaign. W-Soldiers produces it from a finished battle; W-Strategy consumes it. Neither depends on the other's internals.

```gdscript
# Dictionary returned by battle.mission_result() once battle.winner != -1
{
  "outcome": "victory" | "defeat",          # retreat/extraction comes later
  "turns": int,
  "soldiers": [                              # one entry per soldier deployed
    { "roster_id": int, "alive": bool, "hp_start": int, "hp_end": int,
      "kills": int, "shots": int, "hits": int }
  ],
  "aliens_killed": { "<kind>": int },        # e.g. {"whisperer": 3, "rattler": 1}
  "recovered": [ "<item id>" ],              # corpses/tech left on a won field
}
```

Battle input, symmetrically: `Battle.new(seed, setup_units, squad)` where `squad` is an optional array of soldier records from the roster; without it the battle spawns its default squad as now. Fields may be added; existing fields don't change meaning without updating this section.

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

- **W-Campaign UI:** the one strategy screen and the roster screen over W-Strategy and W-Soldiers (M3).
- **W-Balance:** an AI-vs-AI harness running thousands of missions and campaigns, reporting balance numbers on every push (M3 onward).
- **W-Dread:** panic, mind effects, infestation, motion tracker, darkness and the dread-screen art (M4).
- **W-Content:** more aliens, weapons, maps and research, as data where possible.
- **W-Story:** the opening, a few turning points and the endings (SPEC §3). Agents draft; the creator curates.
- **W-Feel:** works through the feel backlog in batches.

## 6. Feel backlog

Polish items noticed in play. Batched, not single-threaded.

- Action pips are still unclear to the creator (revisit after playtest feedback).
- Overwatch hold-fire presentation: lines plus banner are a first pass; check in playtest whether players understand it.
- Tight squads block a lot of overwatch: is the 8-tile stray overshoot too punishing?
- Synthesized sounds need a listening pass (levels, harshness).
- Dread screen is plain black; needs art (W-Dread).

## 7. Decisions only the creator makes

- Art direction (from W-Art).
- Tone and how far the horror goes, within SPEC §3.4.
- Difficulty targets.
- What gets cut when something is late or not fun.
- Whether a milestone's exit criterion was met.
