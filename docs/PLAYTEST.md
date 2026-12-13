# Deep Vigil — Playtest kit

**Milestone:** M2 ([ROADMAP §3](ROADMAP.md#3-milestones-ordered-by-what-each-proves)) · **Owner:** W-Playtest

How to build the playtest builds, put them on a private itch.io page, and turn what testers send back into something you can replay.

---

## 1. What a tester gets, and what comes back

1. They download a build from a private itch.io page and play. Their first mission is always **map 7**, the same for everyone, so reports compare. "Play again" picks a new map.
2. The game records every command as it happens, to a log on their disk. The log is written every frame, so a crash or a force-quit still leaves a replayable log.
3. When the mission ends, the **end screen** shows who lived, who died, hostiles killed and turns, with *Play again*, *Send feedback…* and *Quit*.
4. **F8** at any moment opens the same feedback form, and marks that exact moment in the log. A tester who gets bored or confused can report it right then, without finishing the mission.
5. The form asks the three playtest questions (best moment, when bored, what confused) and saves **one zip**, then opens the folder holding it. The tester sends you that one file (Discord, email, whatever you use).

The zip contains:

| File | What it is |
|---|---|
| `feedback.txt` | Their answers, the build, the map and the outcome. Readable as is |
| `summary.json` | The same, plus each soldier's fate and kills by alien type |
| `replay/*.dvlog` | The mission's command log: seed, build stamp, every command, flagged moments, the end-state digest |
| `previous-session-ended-unexpectedly/*.dvlog` | Only if their previous session crashed or was killed: that session's log |
| `engine-logs/*.log` | Godot's own log for this session and the two before: script errors and crash backtraces |

If a tester can't find the zip, the files are here:

- macOS: `~/Library/Application Support/Deep Vigil/playtest/`
- Windows: `%APPDATA%\Deep Vigil\playtest\`

## 2. Replaying what a tester sent

```bash
/Applications/Godot.app/Contents/MacOS/Godot --headless --path game --script res://tools/replay.gd -- ~/Downloads/deep-vigil-report_….zip
```

The tool accepts the zip or a bare `.dvlog`, and prints the battle's final state. It ends with one of:

- `REPRODUCED: N commands, final state <digest> (matches the recorded end state)` — the replay is exact.
- `DIVERGED at command K: …` — the replay stopped matching the game at command K (see below).

To look at a moment rather than the end:

- `-- <file> --mark=1` stops at the first moment the tester flagged with F8 (or opened the form from the end screen).
- `-- <file> --upto=N` stops after N recorded commands.

Both print every unit's position, health and pips at that point. An alien turn runs as one block, so a stop point lands before or after a whole alien turn, never inside it.

**Replays only reproduce on the rules of the build that recorded them.** Each log's header carries the build stamp (`version` and git `commit`). If a log diverges, check out that commit (`git worktree add /tmp/dv-<commit> <commit>`) and replay it there. A commit ending in `-dirty` was built from uncommitted changes and may not reproduce anywhere.

How it works: only Vigil's commands (and end-of-turn) are re-issued. The AI regenerates every alien command from the same seed, and each regenerated command is checked against the one recorded. So a replay also tests determinism.

## 3. Building the playtest builds

One-time setup: Godot 4.8 at `/Applications/Godot.app`, with its export templates installed (Godot editor → **Editor → Manage Export Templates → Download and Install**, or unpack `Godot_v4.8-stable_export_templates.tpz` into `~/Library/Application Support/Godot/export_templates/4.8.stable/`).

Then, from the repository root:

```bash
game/tools/export.sh
```

It runs the tests, stamps the build with the version from `project.godot` and the current git commit (`game/build_info.json`, not committed), and writes:

- `game/export/DeepVigil-macOS.zip`: a universal (Apple Silicon and Intel) app, signed with your Developer ID and, once the notary profile exists, notarized and stapled (see below)
- `game/export/DeepVigil-Windows.zip`: `DeepVigil.exe`, a single file with the game data embedded

Commit before exporting, so the stamp names a real commit and replays can be matched to their rules. Bump `config/version` in `game/project.godot` when you send testers a new build.

To check a build before uploading it, unzip it and run it once: the first line it logs is `playtest: logging to …`.

### Signing and notarizing the macOS build

`export.sh` hands the macOS zip to `game/tools/sign_macos.sh`, which re-signs the app with your Developer ID (hardened runtime, secure timestamp, no entitlements: GDScript needs no JIT and the game loads no plug-in libraries), submits it to Apple's notary service, staples the ticket, and prints Gatekeeper's verdict. A notarized build opens with no warning for testers.

One-time setup on the machine that builds:

- The **Developer ID Application** certificate in your login keychain (already there).
- A notarytool keychain profile named `deepvigil`. It keeps your Apple credentials in the keychain; nothing goes in the repo or the build log:

  ```bash
  xcrun notarytool store-credentials deepvigil
  ```

  It asks for your Apple ID, team ID (`UFVW6X98AB`) and an app-specific password from <https://account.apple.com> → Sign-In and Security → App-Specific Passwords.

What the end of the export log tells you:

| Last lines | Meaning |
|---|---|
| `source=Notarized Developer ID` … `signed, notarized and stapled` | Ready to upload. Testers see no warning |
| `!! NOT NOTARIZED: notarytool keychain profile "deepvigil" is missing…` and `source=Unnotarized Developer ID` | Signed only; create the profile above and export again. Testers would need the fallback steps in section 6 |
| `!! NOT NOTARIZED: Apple returned "Invalid"` | Apple rejected it; the line gives the `notarytool log` command that says why |
| `!! NOT SIGNED: identity … is not in the keychain` | Built on a machine without the certificate: ad-hoc signed, as before |

Options: `DEEPVIGIL_SIGN_IDENTITY` picks another signing identity; `DEEPVIGIL_NOTARY_PROFILE=` (empty) signs without notarizing, for an offline build. Notarization uploads the build to Apple and usually takes a few minutes. To sign an existing zip again on its own: `game/tools/sign_macos.sh game/export/DeepVigil-macOS.zip`.

## 4. Setting up the private itch.io page (one time, you do this)

1. Create an itch.io account if you don't have one, and sign in.
2. **Dashboard → Create new project.**
   - Title: Deep Vigil. Kind of project: **Downloadable**. Classification: Game.
   - Pricing: **No payments**.
   - Visibility & access: **Restricted** (only you and people you give access to can see it). Save it as a **Draft** until the first upload is done.
   - Paste the tester instructions from section 6 into the description.
3. Give testers access, either:
   - **Distribute → Download keys:** generate one key per tester and send each their link, or
   - **Edit → Visibility & access → Restricted → password:** one password for everyone.

## 5. Uploading with butler (each new build)

One-time: install butler from <https://itch.io/docs/butler/> (the itch app can install it too), then sign in:

```bash
butler login
```

Each build (replace `YOURNAME` with your itch.io username). The export writes the version and commit to `game/export/userversion.txt`, which itch shows testers:

```bash
game/tools/export.sh
```

```bash
butler push game/export/DeepVigil-macOS.zip YOURNAME/deep-vigil:mac --userversion-file game/export/userversion.txt
```

```bash
butler push game/export/DeepVigil-Windows.zip YOURNAME/deep-vigil:windows --userversion-file game/export/userversion.txt
```

Channel names with `mac` and `windows` in them are tagged with the right platform automatically. Check with `butler status YOURNAME/deep-vigil`. Testers who use the itch app get each new build as an update.

## 6. Tester instructions (paste onto the itch.io page)

> **Deep Vigil — playtest build.** Thanks for playing. This is a gray-box prototype: the art is placeholder; the question is whether it's fun.
>
> **Install.** Download the build for your computer and unzip it.
> - **macOS:** open "Deep Vigil (tactical prototype)". If macOS says it can't verify the app anyway, open it once, click *Done*, then go to **System Settings → Privacy & Security**, scroll down and click **Open Anyway**.
> - **Windows:** if "Windows protected your PC" appears, click **More info → Run anyway**.
>
> **Play** one mission. Controls are listed along the bottom of the screen. Clear the area of hostiles, or lose the squad trying.
>
> **Tell us about it.** When the mission ends, press **Send feedback…**. Or press **F8 at any moment**, especially when you're bored or confused: it marks that exact moment for us. Answer three short questions, press *Save report*, and send us the zip file it shows you. It contains your answers and a replay of your mission, nothing else from your computer.

## 7. What the kit does not do

- The game never uploads anything. Testers send the zip themselves. (The only upload in the build process is the macOS build going to Apple's notary service.)
- No crash *handler* runs inside the game: Godot gives scripts no reliable hook when the engine itself crashes. Instead, the log is always on disk, the next session's report carries the unfinished log, and Godot's own log holds any backtrace.
- The replay tool is headless: it rebuilds the battle state and prints it. Watching a replay in the game window is not built (see the open questions in the hand-off).

## 8. Files

| File | Reads | Writes | Does NOT touch |
|---|---|---|---|
| `game/sim/replay.gd` | A log; the Battle's public API | A rebuilt Battle; the log line format | Files other than logs, the scene tree, how commands resolve |
| `game/view/playtest.gd` (autoload `Playtest`) | The running scene's `battle`, read-only | `user://playtest/logs/` (log, summary), reports via `report.gd`; `next_seed` | Battle state, the tactical view's nodes, the network |
| `game/view/end_screen.gd` | `Playtest.summary()` | Play again (`next_seed`, scene reload), opens feedback, quit | Battle state, the log |
| `game/view/feedback_panel.gd` | The tester's answers | A report zip via `Playtest.make_report()` | Battle state, the network |
| `game/view/report.gd` | Log, summary, Godot's logs, an unclosed earlier log | One zip in `user://playtest/reports/` | The logs themselves, the network |
| `game/tools/replay.gd` | A log or report zip | Standard output | Any file |
| `game/tools/export.sh` | Sources, git HEAD, Godot and its templates | `game/build_info.json` (removed after export), `game/export/` | Git state, itch.io |
| `game/tools/sign_macos.sh` | The macOS zip, the keychain identity and notary profile | The same zip, signed, notarized and stapled; Gatekeeper's verdict | The Godot export, the Windows build, credentials (never read or printed) |
| `game/view/autoplay.gd` | The running battle | Commands through the view's own path (`--autoplay` only) | Battle state directly |
| `game/export_presets.cfg` | — | Export settings for macOS and Windows | — |

`game/view/main.gd` has two playtest lines: the game-over hook that opens the end screen, and the starting seed read from `Playtest`.

### Verifying the kit end to end

```bash
/Applications/Godot.app/Contents/MacOS/Godot --path game -- --autoplay --autoplay-shot=/tmp/dv_end.png
```

This plays map 7 in the game window, through the same view path a mouse click takes, then saves the end screen (`/tmp/dv_end.png`) and the feedback form (`/tmp/dv_end_feedback.png`), builds a report zip, and prints its path. Replay that zip with section 2 to see the round trip. Add `--autoplay-turns=2` to quit mid-mission instead.
