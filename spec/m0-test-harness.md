# Spec: test-harness (M0-2)

> Status: Done. Parent: spec/architecture.md v0.2. Requires: repo-setup (done).

## 1. Goal

Run tests with one command, and run the same tests and lint automatically on every PR. Every later module works on top of this: implement → run only the relevant tests → full automatic check on the PR.

## 2. Deliverables

### 2.1 Test framework: GUT

- GUT 9.7.1 (latest stable for Godot 4.x) is vendored into `addons/gut/` and committed, so a clone runs tests with no extra install.
- Enabled as an editor plugin (`[editor_plugins]` in `project.godot`); tests also run from the GUT panel in the editor.
- `.gutconfig.json`: test dir `res://tests`, include subdirs, file prefix `test_`, exit after run.
- Addon code is excluded from GDScript warnings (Godot's default `exclude_addons`), so the project's "untyped = error" rule does not hit GUT.
- Verified beforehand: GUT 9.7.1 runs headless on Godot 4.7.2; exit code 0 on pass, 1 on fail; single-file runs work.

### 2.2 Test conventions

- Location: `tests/unit/` (per module, core logic without nodes), `tests/integration/` (multiple modules or scenes together).
- File name: `test_<module id with underscores>.gd` (e.g. `test_rng.gd`). Function name: `test_<what it checks>`.
- Every test script `extends GutTest` and is statically typed.
- One sample test, `tests/unit/test_sanity.gd`, checks that the harness itself works.

### 2.3 Local command: `tools/test.ps1`

| Usage | Runs |
| --- | --- |
| `tools/test.ps1` | All tests |
| `tools/test.ps1 -File tests/unit/test_rng.gd` | One file |
| `tools/test.ps1 -Dir tests/unit` | One folder |

- Godot path comes from the `GODOT` environment variable (console exe). If missing, print setup instructions and exit.
- If `.godot/` is missing, run `--headless --import` once first (a fresh clone has no class cache and would fail otherwise).
- Pass GUT's exit code through (0 pass, 1 fail), so agents and CI can judge success without parsing output.

### 2.4 Lint and format: gdtoolkit

- gdtoolkit 4.5.0 (`gdformat`, `gdlint`). Team PCs install it with `pip install gdtoolkit` per the setup checklist.
- `gdlintrc`: default rules + max line length 120.
- Targets: `core/`, `app/`, `presentation/`, `tests/`. `addons/` excluded.
- `tools/lint.ps1`: runs `gdformat --check` and `gdlint`. `-Fix` runs `gdformat` to rewrite files.

### 2.5 CI: `.github/workflows/ci.yml`

- Triggers: every PR, pushes to main.
- Runs on Ubuntu. Reads the Godot version from `.godot-version`, downloads the official release, caches it.
- Checkout does not fetch LFS (`lfs: false`). Logic tests need no assets, and this saves the free LFS bandwidth (10 GiB/month).
- Steps: checkout → set up Godot → `--import` → full GUT run → gdtoolkit lint.
- Result shows as pass/fail on the PR.

### 2.6 Claude Code auto-format hook

- PostToolUse hook in `.claude/settings.json`: right after Claude Code creates or edits a `.gd` file, run `gdformat` on that file only.
- Hook script: `tools/hooks/format-gd.ps1`. Does nothing if the path is not `.gd` or is under `addons/`.
- Formatting only, no tests (tests in a hook would run on every edit and waste tokens and time).
- Silently skips on PCs without gdtoolkit (never blocks work).

### 2.7 Docs

- Fill in the real commands (`tools/test.ps1 -File ...`, `tools/lint.ps1`) in the CLAUDE.md test section.
- Add `addons/gut/`, `tools/`, `.github/workflows/` lines to `docs/MAP.md`.

## 3. Completion criteria

1. `tools/test.ps1` on Windows passes the sample test with exit code 0.
2. A deliberately failing test gives exit code 1 (delete it afterwards).
3. `tools/test.ps1 -File tests/unit/test_sanity.gd` runs only that file.
4. `tools/test.ps1` works in a fresh clone (no `.godot/`).
5. `tools/lint.ps1` passes on the sample test.
6. CI runs on this work's PR and shows pass.
7. When Claude Code saves a misformatted `.gd`, the hook fixes it.

## 4. Out of scope

Determinism replay-hash test (added by state-serialization), balance simulation (M3), coverage, Windows CI runners.

## 5. Boundaries

- **Always:** prefer file- or folder-scoped test commands.
- **Ask first:** changing the GUT version, adding CI steps (build, deploy, etc.).
- **Never:** fetch LFS in CI; attach tests to Claude Code hooks (hooks format only).

## 6. Work breakdown

1. Add GUT, `.gutconfig.json`, sample test
2. `tools/test.ps1`, `tools/lint.ps1`, `gdlintrc`
3. CI workflow
4. Auto-format hook
5. Update CLAUDE.md and MAP.md; verify criteria (1–5 and 7 on a real Windows machine)

## 7. Impact

- Every later module's tests depend on this framework and command format. Switching frameworks later means migrating all tests, so fixing it now is cheapest.
- With CI in place, "PR → CI pass → merge" actually works. Without branch protection, a merge that skips CI would still be possible (decision 4).

## 8. Decisions

1. **Add GUT:** approved.
2. **Claude Code hook:** included in this work (2.6).
3. **Lint strictness:** format (`gdformat --check`) and rule (`gdlint`) violations fail CI.
4. **Branch protection:** applied. After CI ran once on this PR, main got "PR required + CI pass required" (a check name must exist once before it can be selected as required).
