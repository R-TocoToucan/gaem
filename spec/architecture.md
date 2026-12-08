# Architecture v0.3

> Based on design doc v0.5. Splits the whole game into modules and lays out dependencies and milestone placement. Module IDs are used verbatim in specs, plans, and issues.
> Reflects the v0.1 review (section 7) and the decision to build the app foundation first. A Korean copy lives in Notion ("전체 설계도 v0.2"); this file is the source of truth.

## 1. Design principles

1. **Logic and presentation are separate.** Game logic (core) never references presentation nodes. Logic takes commands and emits events; presentation only subscribes to events.
2. **Determinism.** Same seed and same command sequence give the same result. Logic uses integers and only data structures with guaranteed iteration order. The logic layer does not use the node tree, signals, or time APIs (enforced by rules files and lint). CI always includes a replay-hash test.
3. **Data-driven.** Cards, enemies, equipment, relics, events, node sets, and stage gimmicks are defined as data. Unresolved design questions (card duplicates, swap timing, penalty values, status-effect list, attribute trigger effects, etc.) live in config or data, not code, so development never waits on design decisions.
4. **N-party structure.** Never hard-code the party size to 3. Each character slot is assigned a controller (local / AI / remote).
5. **Versioned save formats.** Every saved record has a version field. A content ID never changes once assigned.
6. **Single path.** User-facing text, input, volume, UI style, and settings each go through exactly one place (string table, input action list, audio buses, theme, settings file). No raw text or keys in code.

## 2. Layers

```
[L5 Platform/release]  options-ui, translation, platform-steam, build-release
[L4 Multi/raid]        net-session, backend-services, raid-mode, deck-archive
[L3 Meta/content]      meta-progression, content-pipeline, balance-sim, audio
[L2 Run]               run-state, map-gen, node-handlers, loadout, reward, event-system, stage-gimmick,
                       trace-records, knockout-penalty, run-presentation
[L1 Combat]            combat-state, turn-order, deck-cycle, effect-library, trigger-pipeline, card-resolution,
                       status-system, item-effects, character-kit, knockout, part-system, attribute-gauge,
                       environment-effects, enemy-ai, combat-presentation, combat-ui
[L0 Foundation]        repo-setup, test-harness, app-foundation, rng, data-defs, command-event,
                       state-serialization, controller-slots, debug-tools
```

Dependencies point only from upper layers to lower ones. Dependencies within a layer are listed in the tables below.

## 3. Modules

### L0 Foundation (M0)

| Module ID | Responsibility | Depends on |
|---|---|---|
| repo-setup | Godot project, folder layout, .gitignore/.gitattributes (LFS), CLAUDE.md, docs/MAP.md | — |
| test-harness | GUT, headless test commands (PowerShell, per file and full), GitHub Actions CI (Linux, no LFS fetch) | repo-setup |
| app-foundation | Shared app skeleton. Details in 3.1 | test-harness |
| rng | Per-purpose RNG streams from one seed, state save/restore | test-harness |
| data-defs | Base classes for content data, fixed ID scheme, registry and loader, validation | test-harness |
| command-event | Command queue, event definitions and bus, event log | test-harness |
| state-serialization | Serialization base, version field and migration hook, replay hash | rng, data-defs |
| controller-slots | Controller interface (local / AI / remote placeholders) | command-event |
| debug-tools | Event log viewer, seeded re-run, developer console | command-event, state-serialization, rng |

#### 3.1 app-foundation details

Build only the skeleton. No visible options screen and no real translations.

| Item | Skeleton to build | Deferred |
|---|---|---|
| Resolution | Base resolution, stretch mode, window mode in project settings | Resolution menu |
| Audio | Master, music, SFX, UI buses; per-bus volume wired to the settings file | Volume sliders |
| Input | Action name list (confirm, cancel, select card, etc.) with default keys. Code checks action names only | Rebinding, gamepad |
| Strings | String table (CSV, first column key + one column per language, Korean filled in), key naming rule, sentence-assembly rules from 3.2 | Real translations |
| UI theme | Theme resource with default font, sizes, colors | Per-screen design |
| Settings | Settings file save/load, defaults, version field. Separate location and format from run saves | Options screen |
| Scene flow | Minimal title → empty game screen → title flow, pause | Loading transitions, real menus |

#### 3.2 Sentence-assembly rules

1. All user-facing text is referenced by string-table key. No literal text in code.
2. Values and names are inserted through named placeholders (e.g. `{damage}`, `{target}`), never by concatenation. Placeholder position may differ per language.
3. Names that vary by situation (card names, enemies, status effects, equipment, attributes, etc.) are passed as the content's key in the placeholder and swapped for the current language's name at display time. Each name is translated only at its content key.
4. Fixed sentences are translated as-is.
5. Korean particles (을/를, 이/가, 은/는, 으로/로) are chosen automatically from the final consonant of the inserted name (e.g. `{target:을}`).
6. Key naming: `CATEGORY_SUBJECT_USE`, uppercase with underscores (e.g. `CARD_STRIKE_NAME`, `CARD_STRIKE_DESC`, `UI_CONFIRM`).

### L1 Combat (M1a, M1b)

| Module ID | Responsibility | Depends on | Milestone |
|---|---|---|---|
| combat-state | Combat state model: allies, enemies, parts; HP, shields; deck, hand, discard; energy | data-defs, state-serialization | M1a |
| turn-order | Round flow (speed assignment and draw → actions → end), speed-ordered action queue, ties go to allies, boss action count | combat-state, command-event, rng | M1a |
| deck-cycle | 9-card deck, per-round draw, hand kept between rounds, refill, scheduled draw bonuses | combat-state, rng | M1a |
| effect-library | Effect atoms: damage, shield, draw, apply status, speed manipulation, heal, etc. | combat-state | M1a |
| trigger-pipeline | Event → collect registered triggers → sort by priority → run effect queue; chain termination rules | effect-library, command-event | M1a |
| card-resolution | Card play validation (cost, target), effect execution, keyword trigger registration | trigger-pipeline, turn-order, deck-cycle | M1a |
| enemy-ai | Enemy action choice and intent display, per-part patterns | turn-order, effect-library | M1a |
| combat-ui | Hand, targeting, speed-order timeline, enemy intents (text and rectangles in M1a) | controller-slots, app-foundation | M1a |
| status-system | Status-effect stacking, duration, triggers; the M1b list is the one the sample content uses (data) | trigger-pipeline | M1b |
| item-effects | Register equipment and relic rule changes as triggers | trigger-pipeline | M2 |
| gauge | Generic counter owned by a character or the battlefield: gain/decay rules, tiers, max event, reset (data) | trigger-pipeline | M1b |
| character-kit | Character-specific rules built on gauges and triggers (tier effects, max event, last stand) | gauge, trigger-pipeline | M1b |
| knockout | Knockout check (immediately at 0 HP), in-combat revive | combat-state, trigger-pipeline | M1b |
| part-system | Enemy parts: one shared HP per enemy, per-part stagger, break results (disable, permanent weakening, weaken, expose; parts are never removed), per-part actions | combat-state, turn-order | M1b |
| attribute-gauge | Battlefield-wide attribute gauge (a battlefield-owned gauge); temporary bonus effect at threshold | gauge | M1b |
| environment-effects | Random environment effects, applied alongside attribute triggers | trigger-pipeline, rng | M2 |
| combat-presentation | Events → animation, VFX, SFX, hit-stop; speed-up and skip | command-event (subscribe only), app-foundation | M1b |

### L2 Run (M2)

| Module ID | Responsibility | Depends on |
|---|---|---|
| run-state | Run state: party, decks and side storage, equipment and relics, HP, position | combat-state, state-serialization |
| map-gen | 3 node sets per act + boss, about 4 set candidates, guaranteed required nodes | rng, data-defs |
| node-handlers | Combat, shop, event, rest, scout, treasure, swap nodes | run-state, map-gen |
| loadout | Deck, storage, equipment swap rules and UI; swap timing as config | run-state |
| reward | Combat rewards: cards (picked per character), equipment (one shared pick). M1b drives only the screen with a run-state stand-in | run-state, rng |
| event-system | Event data format (choice, party-condition, card-submission), result application, multiplayer choice rights | run-state, data-defs |
| stage-gimmick | Stage-level gimmick definitions and their application to combat | data-defs, combat-state |
| trace-records | Swap-node record creation, storage, lending pool (local first; server in L4) | run-state, state-serialization |
| knockout-penalty | Auto-revive after combat and penalties (max HP loss, low HP, base ability sealed); clearing conditions | run-state, knockout |
| run-presentation | Map, set selection, node screens, run HUD | run-state (subscribe), app-foundation |

### L3 Meta/content (M3)

| Module ID | Responsibility | Depends on |
|---|---|---|
| meta-progression | Unlocks (equipment, cards, stages, characters), unlock checks, profile save | run-state, state-serialization |
| content-pipeline | Spreadsheet → CSV → Godot resources, data validation | data-defs |
| balance-sim | Bulk headless simulation with AI controllers, metric aggregation (CI only) | controller-slots, run-state |
| audio | SFX and music playback, event hookup (buses come from app-foundation) | command-event (subscribe), app-foundation |

### L4 Multi/raid (M4, M5)

| Module ID | Responsibility | Depends on |
|---|---|---|
| net-session | Co-op session: lobby, command sync (ADR-004), reconnect, async validation | controller-slots, command-event, state-serialization |
| backend-services | Swap-node record storage and lookup (ADR-006), raid matchmaking if needed | trace-records |
| deck-archive | Save end-of-run decks (9-card deck + storage + equipment) | run-state |
| raid-mode | Raid-specific lineup rules, N-player boss fights, no-upgrade rule | deck-archive, all of L1 |

### L5 Platform/release (M6)

| Module ID | Responsibility | Depends on |
|---|---|---|
| options-ui | Options screen: resolution, volume, rebinding, accessibility (presentation speed and skip) | app-foundation |
| translation | Additional language translation and review | app-foundation |
| platform-steam | Achievements, cloud saves, Steam networking | net-session, meta-progression |
| build-release | Windows export, version tagging, release procedure | test-harness |

## 4. Milestones

| Milestone | Goal (playable result) | Modules |
|---|---|---|
| M0 | Tests run; title ↔ empty game screen (complete) | All of L0 |
| M1a | One full combat with text and rectangles only (complete) | L1 modules marked M1a |
| M1b-1 | Combat rules with the sample content: shared-HP parts, statuses, gauges and character kits, card keywords, knockout. 3 sample characters (9-card starter decks + reward pools as data), 7 sample enemies incl. a 2-part elite and a 4-part boss | part-system, status-system, gauge, character-kit, knockout, card keywords (card-resolution), sample content |
| M1b-2 | Attribute gauge skeleton (1 placeholder attribute), minimal presentation, reward screen (stand-in) | attribute-gauge, combat-presentation, reward (stand-in) |
| M2 | One-act run (3 node sets + boss), mid-run save | All of L2 |
| M3 | Full run, meta unlocks, content pipeline, balance simulation | All of L3 |
| M4 | Co-op multiplayer run (up to 3 players), shared swap-node records | net-session, backend-services |
| M5 | Raid prototype | deck-archive, raid-mode |
| M6 | Release prep | All of L5 |

### M0 build order

1. repo-setup
2. test-harness
3. app-foundation ∥ (rng, data-defs, command-event) — the app/environment side and the logic side do not depend on each other, so two people can work in parallel
4. state-serialization, controller-slots
5. debug-tools

## 5. Key technical decisions (ADRs)

| ID | Decision | When |
|---|---|---|
| ADR-001 | Integer-only logic, float ban scope, forbidden API list for the logic layer | M0 (accepted) |
| ADR-002 | Data format: .tres by default; when to add CSV conversion | M0 |
| ADR-003 | Trigger processing order and chain termination (fixed by the trigger-pipeline spec) | Before M1a starts |
| ADR-004 | Multiplayer sync model (lockstep / host relay) and network layer (Steam / ENet) | Before M1a ends (affects command format) |
| ADR-005 | Save format, migration policy, state hash | M0 (with state-serialization) |
| ADR-006 | Swap-node record storage: own server / Steam leaderboard UGC attachments | M3 |

## 6. Open questions for design

- Supported languages and input devices (mouse only / gamepad). The skeleton exists from M0, so a late answer costs little, but decide before designing combat-ui (during M1a).

## 7. Change log

- **v0.3 (2026-12-08)**
  - Design doc v0.5: parts share one HP per enemy and have stagger; break results per boss.
  - Split M1b into M1b-1 (rules + sample content) and M1b-2 (attribute skeleton, presentation, reward).
  - Added the gauge module (shared by character-kit and attribute-gauge). Card keywords stay in card-resolution and effect-library.
  - Moved item-effects and environment-effects to M2 (no design yet).
- **v0.2 (2026-12-01)**
  - Added app-foundation to L0 (skeleton for resolution, audio buses, input actions, string table, UI theme, settings save, scene flow). The former settings-input shrank into options-ui and localization into translation, both kept in L5.
  - Added sentence-assembly rules (3.2).
  - Added trigger-pipeline to remove the card-resolution ↔ status-system cycle. ADR-003 is fixed by this module's spec.
  - Moved reward to L2 (M1b uses a stand-in).
  - Added missing modules: trigger-pipeline, item-effects, character-kit, knockout (L1 check), knockout-penalty (L2 penalty). app-shell merged into app-foundation.
  - Added determinism safeguards to the design principles (forbidden APIs, replay-hash test).
  - Split M1 into M1a/M1b.
  - Moved ADR-004 to before M1a ends; added the Steam leaderboard UGC option to ADR-006.
- **v0.1 (2026-12-01)** First draft.
