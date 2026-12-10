# Repository map

> Folder roles and key file locations. Add one line per new module.

## Root

| Path | Contents |
| --- | --- |
| `project.godot` | Godot project settings: main scene, renderer (Compatibility), GDScript warnings |
| `.godot-version` | Team-wide Godot version |
| `CLAUDE.md` | Agent working rules |
| `.claude/settings.json` | Agent read-deny paths, auto-format hook after `.gd` writes |
| `.gutconfig.json`, `gdlintrc` | GUT run config, gdlint config |
| `.github/workflows/` | CI (`ci.yml`: full GUT run + lint + core check) |
| `.mcp.json` | Shared project MCP servers (Notion) |
| `.vscode/` | VS Code integration (recommended extensions, launch configs) |

## Folders

| Path | Role | Key files |
| --- | --- | --- |
| `core/` | Game logic (no Node/signals/time APIs) | `core/rng/` (rng_stream, rng_service, rng_streams), `core/data/` (content_def, content_registry, `*_def` incl. status_def, break_spec, gauge_def + gauge_gain + gauge_modifier, condition_spec, card_trigger_spec, banner_modifier, encounter_def), `core/common/` (plain_data), `core/combat/` (combat_rules, combat_state + ally/deck/enemy/part_state, combat_setup, deck_cycle, combat_session, unit_ref, turn_order, enemy_brain + enemy_action_spec (enemy actions), encounter_setup (party and session from an EncounterDef, optional decks per slot; default encounter ID), reward_offer (post-combat offers, REWARD stream, deck swap), card_play, part_breaks (break results, recovery) + combat_migrations (combat save v1→v6), statuses (status instances, damage hooks, taunt, consume), gauges (gauge values incl. battlefield gauges in `CombatState.field_gauges`, tiers, last stand, gauge ops), banners (install, activate, energy reserve), card_triggers (persistent card and banner triggers), card_play_state (the card being resolved), trigger_pipeline + trigger + queued_effect, `effects/` (effect_spec, effect_targets, effect_library, break_trigger, status_trigger, gauge_trigger, card_trigger, effect_conditions (conditions, scaling), chain_hits)), `core/debug/` (debuggable_session, replay_file), `core/control/` (slot_table, controller_kinds, control_events, controller, local/ai/remote_controller, controller_hub), `core/save/` (state_hash, save_codec, save_result, migrations, save_store), `core/command/` (command_processor, command_context, game_command, game_event, event_bus, command_log, event_log) |
| `app/` | App skeleton. Autoloads: `Loc` (`loc.gd`: string table, placeholders, Korean particles), `Settings` (`settings.gd`: `user://settings.cfg`, incl. playback speed), `Router` (`scene_router.gd`: screen swap) | `app/main.tscn` + `main.gd` (startup: load/apply settings, go to title), `input_actions.gd` (action-name constants), `party_decks.gd` (memory-only party decks, last encounter, pending reward between fights), `audio_settings.gd`; `default_bus_layout.tres` at root (Master, Music, SFX, UI) |
| `presentation/` | Visuals and UI | `presentation/debug/` (debug-build console + event viewer: `debug_console.gd` logic, `debug_overlay.tscn`; created by `Router`; English literals allowed here), `presentation/combat/` (`combat_screen` + `combat_text`: the combat screen; `combat_playback` (event queue, speed, shown-number lag) + `combat_beats` (event → beat) + `presentation_config` / `presentation.tres` (every playback timing and color)), `presentation/screens/` (`title`, `pause_overlay`, `reward_screen`: stand-in reward pick), `presentation/theme/default_theme.tres` (project theme) |
| `data/` | Content data (`.tres`, one folder per type), retired IDs, string table | `data/rules/combat.tres` (CombatRules numbers), `data/{characters,cards,enemies,encounters}/sample_*` (temporary sample content, M1b-1e), `data/gauges/` (spite, dissonance, sample_lightning_field), `data/attributes/` (placeholder attribute, M1b-2a), `data/statuses/` (placeholder statuses), `data/retired_ids.txt`, `data/localization/strings.csv` (columns `keys,ko,en`; imported to `strings.ko.translation`) |
| `assets/` | Final assets (LFS). Agents must not read | — |
| `tests/unit/`, `tests/integration/` | Tests | `tests/unit/test_sanity.gd` (sample); `tests/fixtures/data/` holds content-loading fixtures and `tests/fixtures/combat/` the combat fixtures (rules, statuses, `fx_*` characters, cards, enemies, encounter); never put fixtures in `data/`; `tests/support/combat_fixture.gd` builds test combats from them; `tests/support/counter_game.gd` is the test game (a `DebuggableSession`) for `tests/integration/test_determinism.gd` |
| `tools/` | PowerShell scripts | `tools/test.ps1` (short output; full log in `logs/test.log`, gitignored), `tools/lint.ps1`, `tools/hooks/format-gd.ps1`, `tools/check-core.ps1` / `.sh` (core forbidden-pattern check; patterns in `tools/core-forbidden.txt`) |
| `addons/gut/` | GUT 9.7.1 test framework (do not edit; excluded from LFS) | — |
| `docs/` | Map, design summary (Korean), ADRs, sample content sheet | `docs/design-summary.md`, `docs/adr/`, `docs/sample-content.md` (M1b-1e content source) |
| `docs/research/` | Research notes (Korean, reference only) | `docs/research/unique-systems-survey.md` (deckbuilding unique-systems survey) |
| `spec/` | Architecture and module specs | `spec/architecture.md`, `spec/capability-map.md`, `spec/m0-*.md` |
