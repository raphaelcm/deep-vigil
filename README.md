# Deep Vigil (working title)

*Formerly "Planetary Defense".*

A single-player, turn-based alien-invasion strategy game, inspired by:

- **X-COM: UFO Defense (1994)**, for its depth: destructible procedural maps, Time Unit tactics, stats that grow with use, and live captures driving research and story.
- **Firaxis XCOM / XCOM 2**, for its readability: cover shields, class skill trees, soldier bonds and trauma, and a strategy layer that pushes back.
- **Space marines vs. hive aliens**, for its tone: motion-tracker dread, sentry guns, dropship lifelines and infestation horror.

The game is designed to run smoothly on modest hardware, with an Apple M3 laptop with 8 GB of memory as the reference machine.

## Status

**Paused 2026-12-16.** Everything is on `main`, in working order, in case the project is picked up again.

**What's playable:** a tactical battle (line of sight, cover, crouching, overwatch, grenades, destructible terrain, evacuation, three alien types) inside a weekly campaign (incidents, research, funding, and a roster of soldiers who are promoted, wounded, tired or killed), through to a final mission. It is made in Godot 4.

- **Run it:** `godot --path game`
- **Test it:** `godot --headless --path game --script res://tests/run_tests.gd`
- **Build it:** `game/tools/export.sh` (see [PLAYTEST.md](docs/PLAYTEST.md))

**Not built:** soldier trauma and panic, infestation, loadouts and storage, interception, gritty organic sound, and final art.

**To pick it up again:** start with the [roadmap](docs/ROADMAP.md). Section 6 holds open feedback from play, and section 7 holds the decisions made so far. Windows that shatter (2026-12-14) are tested in the rules but haven't been checked by eye in the game.

## Documents

- [**High-level game spec**](docs/SPEC.md): start here.
- [Alien roster and ecology](docs/ALIENS.md)
- [Research and tech tree](docs/RESEARCH.md)
- [Vigil identity and style guide](docs/IDENTITY.md)
- Research:
  - [X-COM: UFO Defense (1994)](docs/research/01-xcom-ufo-defense-1994.md)
  - [Firaxis XCOM / XCOM 2 (2012–2017)](docs/research/02-firaxis-xcom-2012-2017.md)
  - [Film, TV and fiction references](docs/research/03-film-tv-references.md)

## Note on originality

This is an original game in the tactics genre, not a remake or clone. All names, creatures, art and story will be original. The research documents reference existing works only to analyze them.

## License

The design docs in `docs/` are licensed under [CC BY-NC 4.0](docs/LICENSE-CC-BY-NC-4.0.txt). Everything else (code, art, audio, name and branding) is all rights reserved. See [LICENSE.md](LICENSE.md).
