# Spec: app-foundation (M0-3)

> Status: Draft, awaiting review. Parent: spec/architecture.md v0.2 (sections 3.1, 3.2). Requires: test-harness (done).

## 1. Goal

Build the app-side skeleton every screen will use: resolution policy, audio buses, input actions, string table and sentence assembly, UI theme, settings save/load, and a minimal scene flow (title → empty game screen → title, with pause). Skeleton only: no options screen, no real translations, no real menus.

This work lives in `app/` and `presentation/`, not `core/`, so ADR-001 does not apply (floats, nodes, signals, and time are allowed). It must still never reach into `core/` state directly.

## 2. Deliverables

### 2.1 Resolution (`project.godot`)

- Base resolution 1920×1080. Stretch mode `canvas_items`, aspect `expand` (wider or taller screens show more space instead of black bars; UI anchors handle the rest).
- Default window: windowed, 1600×900, resizable. Window mode is read from settings at startup (2.6).
- No resolution menu (options-ui, M6).

### 2.2 Audio buses (`default_bus_layout.tres`)

- Buses: `Master`, and `Music`, `SFX`, `UI` routed to `Master`.
- `app/audio_settings.gd`: applies per-bus volume from settings. Volume is stored as an integer percent 0–100 and converted to dB only when applied (0 = muted).
- No sounds, no sliders.

### 2.3 Input actions (`project.godot` input map)

| Action | Default binding | Use |
| --- | --- | --- |
| `confirm` | Left mouse, Enter, Space | Confirm, play selected card |
| `cancel` | Right mouse, Escape | Cancel selection, back |
| `pause` | Escape | Open/close pause overlay (handled after `cancel` finds nothing to cancel) |
| `end_turn` | E | End turn |
| `select_next` / `select_prev` | Tab / Shift+Tab | Cycle selection |
| `card_1` … `card_9` | 1 … 9 | Select hand card by position |

- Code checks action names only, never keys or mouse buttons.
- Action names live in one constants file, `app/input_actions.gd`, and gameplay code uses those constants.
- Gamepad bindings and rebinding are out of scope (open question in architecture section 6).

### 2.4 String table and sentence assembly

- `data/localization/strings.csv`: first column `keys`, then one column per locale. Columns now: `ko` (filled), `en` (left empty). Imported by Godot as translations and registered in project settings; default locale `ko`.
- Keys follow architecture 3.2: `CATEGORY_SUBJECT_USE` (e.g. `UI_TITLE_START`). Content keys come from `ContentDef.name_key()` / `desc_key()`.
- Seed the table with only the keys this work's screens use (title start/quit, pause resume/back to title, empty game screen label).
- `app/loc.gd` (autoload `Loc`):
  - `Loc.text(key: String, args: Dictionary = {}) -> String`: translate `key`, then fill named placeholders `{name}`.
  - A placeholder value that is a content ID (`StringName` matching the ADR-002 ID pattern) is replaced with that content's translated name.
  - Korean particle placeholders `{name:을}`, `{name:이}`, `{name:은}`, `{name:으로}`: choose the particle from the final character of the inserted text.
    - Hangul syllable: has a final consonant → 을/이/은/으로; no final consonant → 를/가/는/로. For 으로/로, a final ㄹ takes 로.
    - Digit: by Korean reading (0, 1, 3, 6, 7, 8 have a final consonant; 2, 4, 5, 9 do not; for 으로, 1, 7, 8 take 로).
    - Anything else (Latin letters, symbols): write both forms, e.g. `을(를)`.
  - Missing key: return the key itself and log a warning once per key (never crash).
- Controls show keys in `.tscn` files (e.g. a Button's text is `UI_TITLE_START`); Godot's auto-translate shows the translated text. No literal display text in `.gd` or `.tscn`.

### 2.5 UI theme

- `presentation/theme/default_theme.tres`, set as the project's custom theme: default font size, base colors for panel, button, and label states.
- Font: no bundled font yet. Godot falls back to the system font for Korean glyphs on Windows. Choosing and bundling a Korean font is an art decision (section 8 item 2).

### 2.6 Settings (`app/settings.gd`, autoload `Settings`)

- Stored with `ConfigFile` at `user://settings.cfg`. Run saves will use a different file and format (state-serialization), never this file.
- Sections and defaults:

| Section | Key | Default |
| --- | --- | --- |
| `meta` | `version` | `1` |
| `display` | `window_mode` | `"windowed"` (`windowed` / `fullscreen` / `borderless`) |
| `audio` | `master`, `music`, `sfx`, `ui` | `80`, `70`, `80`, `80` (percent) |
| `locale` | `language` | `"ko"` |

- `load()` at startup: missing file → defaults; missing or invalid keys → defaults for those keys; unknown `version` → defaults and a warning. Never crash on a bad file.
- `save()` writes all keys. `apply()` pushes window mode, volumes, and locale to the engine.
- The file path can be overridden for tests.

### 2.7 Scene flow

- `app/main.tscn` stays the main scene and hosts `app/scene_router.gd` (autoload `Router`): `go_to(scene_id: StringName)` swaps the current screen. Scene IDs and paths are constants in one place.
- Screens (in `presentation/screens/`):
  - `title.tscn`: Start → game screen; Quit → exit.
  - `game_placeholder.tscn`: an empty screen with one label; `pause` opens the pause overlay.
  - `pause_overlay.tscn`: Resume; Back to title. Pausing sets `get_tree().paused` and the overlay runs with process mode `always`.
- Startup order: `Settings.load()` → `Settings.apply()` → `Router.go_to(&"title")`.
- No loading screens or transitions.

### 2.8 Tests

- `tests/unit/test_loc.gd`: placeholders filled; content-ID placeholder replaced by the content name (use a fixture registry); particle selection for Hangul with and without final consonant, final ㄹ with 으로, digits, Latin fallback; missing key returns the key.
- `tests/unit/test_settings.gd`: defaults when the file is missing; save → load round trip; invalid values and unknown version fall back to defaults (temp file path).
- `tests/unit/test_app_config.gd`: every action in `app/input_actions.gd` exists in the input map; the four audio buses exist with the right routing; every key used in the screens' `.tscn` files exists in `strings.csv`.
- `tests/integration/test_scene_flow.gd`: title → game → pause → title transitions through `Router` work and leave exactly one screen loaded.

## 3. Completion criteria

1. All tests in 2.8 pass with `tools/test.ps1`.
2. On Windows, F5 shows the title in Korean; Start → empty game screen; Escape → pause overlay; Back to title works; Quit exits. (Manual check.)
3. Changing `window_mode` in `user://settings.cfg` to `fullscreen` and restarting opens fullscreen. (Manual check.)
4. `tools/lint.ps1` passes.
5. CI passes on the PR.
6. docs/MAP.md updated (autoloads, screens, settings, string table).

## 4. Out of scope

Options screen, resolution menu, volume sliders, rebinding, gamepad (options-ui, M6); real translations (translation, M6); real menus and loading screens; sounds and music (audio, M3); combat UI (combat-ui, M1a).

## 5. Boundaries

- **Always:** keys and action-name constants only; no literal display text; settings and run saves stay separate.
- **Ask first:** adding a bundled font or any asset, adding a new autoload, changing the base resolution or stretch mode.
- **Never:** read or write `core/` state from app or presentation code (use commands and events once they exist).

## 6. Work breakdown

1. Resolution, audio buses, input map + `input_actions.gd` + config test
2. `strings.csv`, `Loc` with placeholders and particles + tests
3. `Settings` + tests
4. Theme, `Router`, title/game/pause screens + scene-flow test
5. MAP.md; manual checks on Windows

## 7. Impact

- Every screen from M1a on uses `Router`, `Loc`, `Settings`, the theme, and the action constants. Adding a language later means filling a CSV column, not touching code.
- The particle rule keeps Korean sentences correct when names are inserted, which matters because most text inserts card, enemy, or status names.

## 8. Decisions to confirm

1. **Base resolution 1920×1080, `canvas_items` + `expand`, default window 1600×900.** Proposed.
2. **Font:** rely on the system fallback for now; pick and bundle a Korean font (e.g. an OFL-licensed one) with the art direction. Proposed.
3. **Input:** keyboard and mouse only for now; gamepad decided before combat-ui (architecture section 6). Proposed.
4. **Locales:** Korean filled, English column present but empty. Other languages later. Proposed.
