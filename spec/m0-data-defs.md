# Spec: data-defs (M0-3)

> Status: Implemented, awaiting PR review. Parent: spec/architecture.md v0.2. Requires: test-harness (done). Rules: docs/adr/ADR-001-core-determinism.md, docs/adr/ADR-002-content-data-format.md.

## 1. Goal

Provide the base for defining game content as data: definition classes, fixed IDs, a registry that loads and indexes content, and a validator that reports every problem. Later modules add fields and content; this module provides the frame they plug into.

## 2. Deliverables

### 2.1 Base class (`core/data/content_def.gd`)

`ContentDef` (extends `Resource`)

| Member | Purpose |
| --- | --- |
| `@export var id: StringName` | Fixed ID, `<type>.<name>` (ADR-002) |
| `@export var tags: Array[StringName]` | Free-form tags for filtering (e.g. `starter`, `boss`) |
| `func type_prefix() -> StringName` | Overridden per subclass (`&"card"`, `&"enemy"`, ...) |
| `func name_key() -> String` / `desc_key() -> String` | String-table keys derived from the ID (`CARD_KNIGHT_STRIKE_NAME`) |
| `func validate(registry: ContentRegistry) -> Array[String]` | Subclass hook: returns problems, empty if valid |

### 2.2 Definition skeletons (`core/data/`)

Only fields the design has already fixed. Owning modules add the rest later (listed in the "Added by" column). All numeric fields are `int` (ADR-001).

| Class | Prefix | Fields now | Added by |
| --- | --- | --- | --- |
| `CharacterDef` | `character` | `speed_min: int`, `speed_max: int`, `max_hp: int` | character-kit (skills, passives) |
| `CardDef` | `card` | `owner: StringName` (character ID), `cost: int`, `rarity: StringName`, `keywords: Array[StringName]`, `attribute: StringName` (empty = none) | card-resolution, effect-library (effects) |
| `EnemyDef` | `enemy` | `parts: Array[PartDef]` (sub-resources, at least 1) | enemy-ai (patterns) |
| `PartDef` | `part` | `max_hp: int`, `speed_min: int`, `speed_max: int` | part-system (disable rules) |
| `EquipmentDef` | `equipment` | identity only | item-effects |
| `RelicDef` | `relic` | identity only | item-effects |
| `AttributeDef` | `attribute` | `gauge_max: int` | attribute-gauge (trigger effect) |

Built-in checks in each class's `validate`:

- `speed_min <= speed_max`, `max_hp > 0`, `cost >= 0`, `gauge_max > 0`.
- `CardDef.owner` exists and is a `character`; `CardDef.attribute` is empty or an existing `attribute`.
- `EnemyDef.parts` is not empty; part IDs are unique within the enemy.
- Rarity, keyword, and tag values are not validated against a list yet (their lists are undecided design). They must still match `^[a-z0-9_]+$`.

### 2.3 Registry (`core/data/content_registry.gd`)

`ContentRegistry` (RefCounted)

| Method | Behavior |
| --- | --- |
| `load_dir(root: String) -> void` | Recursively load every `.tres` under `root` whose script extends `ContentDef`. Non-content `.tres` (themes etc.) are ignored |
| `add(def: ContentDef) -> void` | Register one definition (used by tests) |
| `has(id: StringName) -> bool` | |
| `get_def(id: StringName) -> ContentDef` | Asserts the ID exists |
| `all_of(prefix: StringName) -> Array[ContentDef]` | All definitions of a type, sorted by ID |
| `validate() -> Array[String]` | Run all checks; return every problem as `"<file or id>: <problem>"` |

Registry-level checks (in `validate`):

1. ID matches `^[a-z]+\.[a-z0-9_]+$`, and its prefix equals the class's `type_prefix()`.
2. File name equals the ID's name part (for loaded files).
3. No duplicate IDs.
4. No ID listed in `data/retired_ids.txt` (one ID per line, `#` comments allowed; missing file = empty list).
5. Each definition's own `validate()`.

- File I/O (`DirAccess`, `ResourceLoader`) is allowed only in `load_dir` and the retired-ID reader. Everything else works on loaded objects.
- Directory listing order is not guaranteed, so nothing depends on load order; `all_of` sorts by ID.

### 2.4 Data folders

- Create `data/characters/`, `data/cards/`, `data/enemies/`, `data/equipment/`, `data/relics/`, `data/attributes/` (with `.gitkeep`), and an empty `data/retired_ids.txt` with a header comment.
- No real game content in this work. Content arrives with M1a/M1b.

### 2.5 Tests

- Fixture content goes in `tests/fixtures/data/` (not `data/`): one character, two cards, one enemy with two parts, one attribute.
- `tests/unit/test_data_defs.gd`:
  1. Loading the fixture folder registers every item; `all_of(&"card")` returns them sorted by ID.
  2. `name_key()` / `desc_key()` derive the expected keys.
  3. Each registry-level check (2.3 items 1–4) reports a problem for a bad definition built in code or a bad fixture, and reports nothing for the good fixtures.
  4. Each per-class check in 2.2 reports a problem when violated.
  5. Several problems at once are all reported, not just the first.
  6. Loading the same folder twice gives the same `all_of` order.
- `tests/unit/test_content_data.gd`: loads the real `data/` folder and asserts `validate()` returns an empty list. This is the CI gate for broken content; it passes trivially while `data/` is empty.

## 3. Completion criteria

1. `tools/test.ps1 -File tests/unit/test_data_defs.gd` and `-File tests/unit/test_content_data.gd` pass.
2. A fixture `.tres` can be opened and edited in the Godot inspector, and its fields show the correct types.
3. `tools/lint.ps1` (including the core check) passes.
4. CI passes on the PR.
5. ADR-002 status changed to "Accepted"; docs/MAP.md updated.

## 4. Out of scope

Card effects and keyword behavior (effect-library, card-resolution), enemy patterns (enemy-ai), spreadsheet/CSV pipeline (content-pipeline, M3), save format (state-serialization), real content.

## 5. Boundaries

- **Always:** follow ADR-001 and ADR-002. Integer fields only. IDs as `<type>.<name>`.
- **Ask first:** adding a field not listed in 2.2, adding a new definition type, changing the ID format.
- **Never:** put test fixtures in `data/`; reference content by file path; change or reuse an ID.

## 6. Work breakdown

1. `ContentDef`, key derivation + tests
2. Definition skeletons with per-class validation + tests
3. `ContentRegistry` (load, index, registry checks, retired IDs) + fixtures + tests
4. Data folders, `test_content_data.gd`
5. MAP.md, ADR-002 accepted

## 7. Impact

- Every content type in the game extends `ContentDef` and is found through `ContentRegistry`.
- Saves, replays, swap-node records, and logs refer to content by these IDs. Because IDs never change and retired IDs are never reused, old records keep pointing at the right content (or at a known-retired one, which state-serialization can migrate).

## 8. Decisions to confirm

1. **String IDs `<type>.<name>`** instead of integer IDs: readable in saves and logs; slightly more memory. Proposed.
2. **Skeleton fields (2.2):** only design-fixed fields now; owning modules add the rest with their specs. Proposed.
3. **Speed and HP on `CharacterDef` / `PartDef` as plain ints:** concrete values come with content in M1a. Proposed.
