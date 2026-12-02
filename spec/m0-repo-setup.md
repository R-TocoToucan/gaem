# Spec: repo-setup (M0-1)

> Status: Done. Parent: spec/architecture.md v0.2

## 1. Goal

Create an empty Godot project repository where two Windows teammates and Claude Code all work by the same rules. No game features in this step.

## 2. Deliverables

### 2.1 Engine and project settings

- Created with the latest Godot 4.7.x stable patch (4.7.2 as of 2026-12-01). The version is recorded in `.godot-version` at the repo root, and the whole team uses that exact version.
- The project lives at the repo root (no subfolder).
- Renderer: Compatibility (see decision 1 in section 8).
- GDScript warnings: untyped declarations and returns are errors, to enforce static typing.

### 2.2 Folder layout

```
/
├─ core/          Game logic. No Node, signals, or time APIs (list fixed in ADR-001)
├─ app/           app-foundation: settings, scene flow, input/audio/theme wiring
├─ presentation/  Visual and UI scenes and scripts. Subscribe to core events only
├─ data/          Content data (.tres), string table (data/localization/strings.csv)
├─ assets/        Final images, sounds, fonts (LFS). Source files (PSD, etc.) live on the cloud drive
├─ tests/         unit/, integration/
├─ tools/         PowerShell scripts (.ps1)
├─ docs/          MAP.md, adr/
├─ spec/          Architecture and specs
└─ addons/        Third-party addons (GUT etc., added by test-harness)
```

Empty folders are kept with `.gitkeep`.

### 2.3 Git settings

- `.gitignore`: `.godot/`, `builds/`, `*.tmp`, OS and editor artifacts. `.import` files and `export_presets.cfg` are committed (Godot 4 recommendation).
- `.gitattributes`:
  - Text files (`*.gd`, `*.tscn`, `*.tres`, `*.cfg`, `*.csv`, `*.md`, `*.ps1`, etc.) are pinned to `eol=lf`, so Windows line endings never cause noise diffs.
  - LFS: `*.png`, `*.jpg`, `*.webp`, `*.wav`, `*.ogg`, `*.mp3`, `*.ttf`, `*.otf`, `*.glb`.
- `.editorconfig`: tab indentation (Godot default), UTF-8, final newline.

### 2.4 Agent settings

- `CLAUDE.md` (50 lines or fewer): one-line project intro, folder roles, hard rules (no Node/signals/time APIs in core, no literal text or keys in code, no reading assets), test commands (filled in after test-harness), scope rule (change only the files the task names).
- `.claude/settings.json`: deny reads of `assets/**`, `.godot/**`, `builds/**`, so large and binary files never burn tokens.
- `docs/MAP.md`: folder roles and key file locations, so agents look things up here instead of crawling the repo.
- `docs/design-summary.md`: summary of the Notion design doc, so agents have design context without Notion.
- `.vscode/`: recommended extensions (godot-tools, Claude Code, EditorConfig), Godot run/debug configs (F5), line-ending and tab settings. The Godot executable path is per-user, so it is set in each user's settings, not in the repo.

### 2.5 Minimal run check

- `app/main.tscn`, an empty scene, is the main scene. The real title screen and scene flow come with app-foundation.

## 3. Completion criteria

1. Opening the project in Godot 4.7.x on Windows shows no errors or warnings.
2. F5 opens an empty window that closes cleanly.
3. `git check-attr -a assets/test.png` shows `filter: lfs` (delete the test file afterwards).
4. Saving and committing a `.gd` file on Windows shows no line-ending changes in the diff.
5. CLAUDE.md is 50 lines or fewer, and Claude Code is denied reads under `assets/`.
6. A fresh clone opens without LFS files (a CI prerequisite).

## 4. Out of scope

GUT, CI, lint (test-harness); resolution, input, audio, string table contents (app-foundation); all game logic.

## 5. Boundaries

- **Always:** static typing, respect folder roles, check completion criteria before committing.
- **Ask first:** adding an addon, changing LFS extensions, changing the renderer.
- **Never:** commit source work files (PSD, etc.) to assets, commit `.godot/`.

## 6. Work breakdown

1. Project, folder layout, .gitignore/.gitattributes/.editorconfig, .godot-version
2. CLAUDE.md, .claude/settings.json, docs/MAP.md
3. Verify criteria 1–6 (1, 2, 4 need a real Windows machine)

## 7. Impact

- Every later module assumes this folder layout and these rules. Changing a folder's role means updating this spec, CLAUDE.md, and MAP.md together.
- LFS extensions directly affect storage (free tier: 10 GiB), so adding one requires sign-off.

## 8. Decisions

1. **Renderer: Compatibility.** OpenGL-based, runs on older and low-end PCs, enough for a 2D card game. Forward+ allows advanced post-processing but needs higher specs. Can be changed later, but shaders and effects would need rechecking.
2. **Engine version: 4.7.2** (`.godot-version`).
