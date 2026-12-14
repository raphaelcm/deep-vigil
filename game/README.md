# Deep Vigil: tactical prototype

This is a gray-box prototype of the tactical layer, built in Godot 4. It is phase 1 of the development plan ([SPEC §11](../docs/SPEC.md#11-development-phases-by-scope-not-dates)).

## Running it

1. Install Godot 4.8+ (the prototype was built and tested on 4.8). On a Mac: `brew install --cask godot`.
2. Open `game/project.godot` in Godot and press **Play** (F5).
3. Or run from a terminal: `/Applications/Godot.app/Contents/MacOS/Godot --path game`

The game opens on a title screen: **Continue campaign**, **New campaign** or **Single mission**. A campaign is saved after every step to `user://campaign/save.json` (on a Mac, `~/Library/Application Support/Deep Vigil/campaign/`).

`-- --campaign-shots=/some/dir` plays a scripted tour of every campaign screen and saves a screenshot of each.

**Creator key: F9.** On the campaign screens (strategy, roster, squad pick), F9 shows the exact numbers behind the plain words players see: each incident's tier, seed and confidence/Bloom/salvage figures, each nation's trust as a number, the Bloom out of 100, research points a week, and mission reports with their numbers. Press F9 again to hide them. It is off at every start and never saved. The wording players see lives in `view/campaign_words.gd`.

Optional user arguments for a single mission go after `--` (any of them skips the title screen):
- `--seed=N` picks the map. The default is 7.
- `--shot=/path/out.png` saves a screenshot and quits.
- Add `--demo` to also play one move and an alien turn, then save a second screenshot (`out_2.png`).
- `--demo-evac` captures a take-off with one soldier left outside: the question (`out.png`), the lift (`out_lift.png`), the field after (`out_after.png`) and the end screen (`out_end.png`).
- Use `--demo-overwatch` instead to show a held overwatch shot, or `--demo-hidden` to capture the hidden-movement screen during the alien turn.

For example: `Godot --path game -- --seed=3 --shot=/tmp/dv.png --demo`

Frame time of the real view, and a screenshot of the world with no overlay:

```bash
/Applications/Godot.app/Contents/MacOS/Godot --path game res://tools/bench_view.tscn -- --seed=3 --bench=600
/Applications/Godot.app/Contents/MacOS/Godot --path game res://tools/bench_view.tscn -- --seed=3 --look-shot=/tmp/world.png
```

## Tests

The simulation core has headless tests:

```bash
/Applications/Godot.app/Contents/MacOS/Godot --headless --path game --script res://tests/run_tests.gd
```

Or `game/tests/run_tests.sh`, which also fails if the runner itself does not run to its summary line (Godot exits 0 when it cannot parse `run_tests.gd`). The runner loads each suite (`tests/test_*.gd`, listed in `SUITES`) at run time: a suite that fails to compile, or any script error during the run, is reported as a failure and the exit code is non-zero.

Balance numbers (W-Balance): `Godot --headless --path game --script res://tools/balance.gd -- --mode=missions|ranks|chain|campaign --n=200`. See the header of `game/tools/balance.gd`.

## Controls

| Input | Action |
|---|---|
| Left-click a soldier / **Tab** | Select / cycle through soldiers |
| Hover a tile | Preview the path and its pip cost. The movement rings show how far each pip takes you |
| Left-click a tile | Move there |
| Hover a visible alien | Preview the hit chance, with the modifier breakdown |
| Left-click a visible alien | Shoot, in the current shot mode |
| **1** / **2** | Shot mode: snap (1 pip) or aimed (2 pips) |
| **G**, then click a tile | Throw a grenade (1 pip). The blast radius is previewed |
| **O** | Overwatch: reserve all remaining pips for reaction shots |
| **X**, then **X** again | Take off: the dropship (the yellow EVAC tiles the squad starts on) leaves and the mission ends. Soldiers inside go home; anyone outside is left behind. The first X shows who goes and who stays; Esc cancels |
| **T** / **F** | Jump the camera to the next enemy in sight, with its odds / fire at it |
| **Space** | End the turn |
| Two-finger swipe, right- or middle-drag, **WASD**, screen edge | Pan |
| Pinch / mouse wheel | Zoom |
| **Q E** | Rotate 90° |
| Right-click (without dragging) / **Esc** | Cancel the current mode |

**Pips:** each soldier has 4 action pips per turn, spent in any mix. Moving costs one pip per movement band (the colored rings). A pip buys the whole band, so if you walk only part of it, the rest stays banked for the rest of the turn and shows as green tiles. That covers resuming a move cut short by contact, and splitting a band into two short moves. Banked tiles are lost on overwatch and at the end of the turn. A snap shot costs 1, an aimed shot 2, a grenade 1. Overwatch saves whatever is left for reaction shots.

**Contact:** a move stops early when the soldier spots an alien the squad couldn't see. You pay only for the distance walked. The ◉ next to a soldier's name counts the enemies they can see. Red rings mark aliens the selected soldier can shoot now. Amber rings, shown while previewing a move, mark aliens they would see from there.

## Milestone 1 scope

**In:**
- A procedural gray-box map: buildings, doors, low walls, crates, containers.
- 4 Action Pips per soldier, with movement bands sized by Mobility (D1).
- Line of sight with corner peeking, and fog of war (unexplored / remembered / visible).
- Cover from edge walls and adjacent objects, plus flanking.
- **Honest hit chances** with a full modifier breakdown, grazes, and damage ranges (D2).
- **Missed shots travel on as projectiles** and can damage terrain or hit other units.
- Destructible walls and objects. Frag grenades.
- Moves halt on new contact, and you pay only for the distance walked.
- **Fire discipline:** a soldier on overwatch holds fire if a squadmate could be hit by a miss, and keeps the pip. Deliberate shots warn ⚠ when a squadmate is in the line of fire. When it happens on the alien turn, you see the shot they held (amber) and the squadmate in the way (red). Aliens have no such discipline.
- **Hidden movement:** when aliens act out of sight during their turn, the board gives way to a HIDDEN MOVEMENT tracker scope: aliens that move unseen show as soft blips (give or take a tile) when the sweep passes, with the distance to the nearest one. Their footsteps, voices, gunfire and collapsing cover are still heard, positioned in stereo where they happen. The screen lifts the moment something comes into view.
- **Sound:** every effect is synthesized at startup (`view/sound.gd`, about 80 ms). There are no audio files.
- Overwatch: each reserved pip pays for one reaction shot, and the Reactions stat sets the penalty.
- Two alien types with **perception-limited AI** (D3):
  - **Whisperers:** ranged attackers with shared sight.
  - **Rattlers:** fast melee attackers that hunt by heat sight and hearing.
- A seeded RNG and a command log, so the simulation is deterministic.

**Next (milestone 2):** fire and smoke, the motion tracker, a full noise model and alert states, night lighting, multi-level maps, concealment.

## Architecture: the contracts

The simulation and the presentation are strictly separated (SPEC §10.3).

| Part | Reads | Writes | Does NOT touch |
|---|---|---|---|
| `sim/tac_map.gd` (map state) | — | Tile, wall and object state | Units, rendering |
| `sim/map_gen.gd` | A seed and a size | A new map, plus spawn lists | Battle state, rendering |
| `sim/los.gd`, `sim/pathing.gd`, `sim/cover.gd` | The map (read-only) | Nothing (pure queries) | Any state |
| `sim/battle.gd` (the tactical sim) | Commands (incl. `take_off` of the dropship) | Battle state; an event list per command | Rendering, input, Nodes |
| `sim/ai.gd` | A perception-filtered view built by the battle | Commands only | The true positions of soldiers it hasn't perceived |
| `sim/campaign.gd`, `sim/roster.gd` | Player verbs / MissionResults | Campaign state / soldier records | Each other, battles, the view |
| `sim/campaign_flow.gd` | Player verbs, MissionResults | Campaign and roster, through their public APIs only; battle setups; saves | Campaign/roster internals, battle rules, the view |
| `view/game.gd` + campaign screens | Input, the flow (read-only) | Flow verbs, the save file | Sim internals, the tactical view's internals |
| `view/sound.gd` | Sound names and world positions from the view | Its own audio players | Battle state, rendering, input |
| `view/look/floodlight.gd` (the look: light, materials, fog of war, atmosphere) | Map geometry when building; unit id, kind and side; the squad's fog sets | Its own nodes, and the wall, object and unit-body nodes it hands the view | Sim state, camera, the gameplay overlays (move bands, rings, labels, tracers), HUD, playback timing, sound |
| `view/look/tracker_screen.gd` (hidden-movement screen: tracker scope) | The view's shown unit positions, the battle's unit list, the camera | Its own drawing, title label and ping sound | Sim state, when the screen shows (the view's playback decides), playback timing, `view/sound.gd` |
| `tools/bench_view.gd` | `--seed`, `--bench=N`, `--look-shot=path` or `--hidden-shot=path` | One `VIEW_BENCH` JSON line, or a screenshot (nothing selected / the tracker once it has a contact) | The view's code (it only moves the camera) |
| `view/*` (presentation) | Battle state (read-only) and events | Commands, through the battle's public API | Battle internals (it never mutates the sim directly) |

Every sim script is a plain `RefCounted` with no scene tree. That keeps it testable headless, and later usable for replays and rewind.
