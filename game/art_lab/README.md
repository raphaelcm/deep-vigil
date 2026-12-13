# Art lab (W-Art)

Three art-direction mockups of the same small map section. They aren't part of the game: nothing here is loaded by `view/` or `sim/`. The comparison and recommendation are in [docs/ART_DIRECTION.md](../../docs/ART_DIRECTION.md).

| Scene | Direction |
|---|---|
| `dir_floodlight.tscn` | A: dark low-poly, lighting-driven |
| `dir_phosphor.tscn` | B: phosphor vector console |
| `dir_dither.tscn` | C: low-res, 16-colour palette, ordered dither |

Open one in the editor and press **F6**, or from the repo root:

```bash
/Applications/Godot.app/Contents/MacOS/Godot --path game res://art_lab/dir_floodlight.tscn
```

User arguments (after `--`): `--shot=/path.jpg`, `--zoom=N` (11 = close; the game's default is 20), `--yaw=deg`, `--bench=N` (render N frames and print timings), `--full` (tile the section to 28×30, the game's map size).

`capture.sh` regenerates every shot in `shots/` and the side-by-side, then runs the benchmark.

## Contracts

| Part | Reads | Writes | Does NOT touch |
|---|---|---|---|
| `section.gd` | Nothing | Nothing (layout data and fog of war) | Anything |
| `lab_base.gd` | `section.gd`, user args | Its own nodes; a screenshot or benchmark line on request | The game's `sim/` and `view/` |
| `dir_*.gd` | `lab_base.gd` hooks | Materials, lights, environment, post-processing | Geometry: every direction renders the same models |
| `compose.gd` | Shot images | One side-by-side image | Anything else |

Exports should exclude `art_lab/*` (an exclude filter in `export_presets.cfg`, which W-Playtest owns).
