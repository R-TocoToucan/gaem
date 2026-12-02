# ADR-002: Content data format and IDs

- Status: Proposed
- Date: 2026-12-02
- Related: spec/architecture.md section 1 principles 3 (data-driven) and 5 (versioned saves), spec/m0-data-defs.md, ADR-001

## Context

Cards, characters, enemies, parts, equipment, relics, attributes, events, and node sets must be defined as data, so unresolved design values never block code. Saves, replays, and swap-node records will reference this content, so each piece of content needs an ID that never changes. The format must be diffable in Git, editable without code, and readable by core without floats (ADR-001).

## Options

| Option | Pros | Cons |
| --- | --- | --- |
| Godot custom `Resource` saved as `.tres` | Text, diffable; typed fields; edit in the Godot inspector; nested sub-resources; loads natively | Godot-specific; bulk editing of many rows is clumsy |
| JSON | Universal, easy to generate | Godot parses all numbers as floats (breaks ADR-001); no types; no editor |
| CSV only | Great for bulk editing in a spreadsheet | No nesting (enemy parts, effect lists); weak typing |

## Decision

### 1. Format

- Content is defined as typed custom `Resource` classes and stored as `.tres` files under `data/`.
- Definition scripts live in `core/data/` and follow ADR-001 (integer fields only, no nodes or signals). `Resource` extends `RefCounted`, so it is allowed in core.
- Nested content (for example an enemy's parts) is stored as sub-resources inside the parent `.tres`.
- `.tres` stays the canonical format until M3. The content-pipeline module (M3) decides whether spreadsheets become the source that generates `.tres`, or `.tres` stays canonical with a CSV export. Definition classes keep fields flat where possible so either path works.

### 2. IDs

- Every content item has `id: StringName` in the form `<type>.<name>`, lowercase with underscores (e.g. `card.knight_strike`, `enemy.stone_golem`). Pattern: `^[a-z]+\.[a-z0-9_]+$`. The type prefix must match the definition class.
- The `.tres` file name equals the name part (`data/cards/knight_strike.tres` holds `card.knight_strike`).
- An ID never changes after it is merged to main. Display names are not IDs: renaming a card changes only its string-table text.
- Removed content puts its ID in `data/retired_ids.txt`. A retired ID is never reused.
- String-table keys derive from the ID (architecture 3.2): `card.knight_strike` → `CARD_KNIGHT_STRIKE_NAME`, `CARD_KNIGHT_STRIKE_DESC`.
- References between content use IDs (e.g. a card's owner is `character.knight`), never file paths. The validator checks that every reference exists.

### 3. Loading and validation

- One registry loads every `.tres` under `data/`, validates it, and indexes it by ID. Iteration over content is always sorted by ID (directory listing order is not guaranteed).
- Validation collects all problems into a list instead of stopping at the first one, so authors see every error at once. A test asserts the list is empty for the real `data/` folder, so CI rejects broken content.

## Consequences

- Designers and Aurora can edit content in the Godot inspector, and Git shows readable diffs.
- Bulk balancing across hundreds of cards is clumsy until M3 adds a spreadsheet path.
- Fixed string IDs make saves, replays, and logs readable, at a small memory cost versus integer IDs.
