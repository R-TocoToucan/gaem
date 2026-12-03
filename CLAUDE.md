# gaem

Party-based (3 characters) deckbuilding roguelike. Godot 4.7.x (`.godot-version`), statically typed GDScript. Whole team on Windows.

## Finding things

- Use `docs/MAP.md` to locate folders and files. Do not crawl the whole repo.
- Design: `spec/architecture.md` (module IDs, dependencies, milestones). Per-module specs live in `spec/`.
- Technical rules: `docs/adr/`. Design summary (Korean): `docs/design-summary.md`; read only the sections you need.
- Design source of truth (Notion MCP): design doc v0.5 `41c1ef2cbd5681ff92ddc41a3d7291b0`, architecture `4291ef2cbd5681ceb596c5c9964f0cb8`. Notion wins if the summary disagrees. Edit Notion only after a human confirms.
- Language: instruction docs (this file, `spec/`, `docs/adr/`, `docs/MAP.md`) are English. Design references (`docs/design-summary.md`, `docs/research/`, Notion) are Korean.

## Folder roles

- `core/` game logic. Takes commands, emits events.
- `app/` settings, scene flow, input/audio/theme wiring.
- `presentation/` visuals and UI. Subscribes to core events only.
- `data/` content data (.tres), string table `data/localization/strings.csv`.
- `tests/` unit/, integration/. `tools/` PowerShell scripts.

## Hard rules

- No Node, signals, time APIs, or float logic in `core/` (full list: ADR-001).
- `core/` never references `presentation/` or `app/`.
- No user-facing text or raw keys in code. Use string-table keys and input action names only.
- Never hard-code the party size to 3.
- Type every declaration and return (untyped is configured as an error).
- Do not read `assets/`, `.godot/`, `builds/`.
- Unresolved design values go in config or data, never hard-coded.

## Scope

- Work as a single agent. No subagents for searches, small edits, or short analysis; only for large, independent tasks.
- Change only the files the task names. Ask first if you need to touch anything else.
- Ask first before adding an addon, changing LFS extensions, or changing the renderer.
- If folder roles change, update `spec/m0-repo-setup.md`, this file, and `docs/MAP.md` together.

## Code style

- Write only what the spec or a test uses. No speculative options, hooks, or "for later" code; delete code your change leaves unused.
- Reuse before writing: check `docs/MAP.md` for an existing helper. Never copy logic; move shared code to `core/common/`.
- New file or class only for a separate responsibility. No one-function classes; no catch-all files (lint caps files at 400 lines, functions at 6 arguments).
- Comments say why, not what. A one-line `##` doc only where the name is not enough. No new markdown files unless the task asks; report results in the PR, not in files.

## Tests

- One file: `tools/test.ps1 -File tests/unit/test_x.gd`; folder: `-Dir tests/unit`; all: `tools/test.ps1`. Exit code 0 = pass.
- Lint and format: `tools/lint.ps1` (`-Fix` to auto-format). Requires the `GODOT` environment variable.
- While editing, run only the tests for the module you touched. Run the full suite once when done.
- Do not rerun the same tests without a reason.
- Never paste whole test or build logs. `tools/test.ps1` prints only the failure summary; if that is not enough, search `logs/test.log` for the failing test and read only around it.
- How much to test: foundation and determinism (core base, saves, replay) → thorough. Gameplay rules whose design is still open (combat, card effects) → 1–2 happy-path tests until the design is fixed. UI layout and visuals → no tests; check by running. Balance numbers → never tested (they are data).

## Commits

- Short feature branch → PR → merge after CI passes (main is protected). Commit messages: `type: summary`.
