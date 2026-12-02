# Capability Map: M0 foundation

> Full structure: spec/architecture.md (v0.2). This document covers M0 only.

| Module id | Responsibility | Depends on |
|---|---|---|
| repo-setup | Godot project, folder layout (core/data/presentation/app/tests/docs), .gitignore, .gitattributes (LFS), CLAUDE.md, docs/MAP.md | — |
| test-harness | GUT, headless test commands (per file / full, Windows PowerShell scripts), GitHub Actions CI (Linux, no LFS fetch) | repo-setup |
| app-foundation | Resolution policy, audio buses, input action list, string table (CSV) and sentence-assembly rules, UI theme, settings save/load, title and scene-flow skeleton | test-harness |
| rng | Per-purpose RNG streams (map, combat, reward, event, shuffle) from one seed; stream state save/restore | test-harness |
| data-defs | Data formats (Resource) for cards, enemies, parts, equipment, relics, attributes; fixed ID scheme; registry and loader; validation | test-harness |
| command-event | Command queue, event definitions and bus, event log | test-harness |
| state-serialization | Combat and run state serialization (save/load), version field, replay hash | rng, data-defs |
| controller-slots | Per-slot controller interface (local / AI / remote placeholders) | command-event |
| debug-tools | Event log viewer, seeded re-run, developer console | command-event, state-serialization, rng |

Build order: repo-setup → test-harness → app-foundation ∥ (rng, data-defs, command-event) → state-serialization, controller-slots → debug-tools

Out of scope (M1 and later): combat rules, speed queue, part and attribute logic, real UI screens, options screen, translation work, map generation, asset pipeline, multiplayer networking

Environment: whole team on Windows. Local commands are PowerShell scripts (.ps1); CI runs headless on Linux.
