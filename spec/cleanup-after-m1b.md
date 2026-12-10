# Spec: cleanup after M1b

> Status: Draft. Scope: remove unused code and stale text found in a review of `main` after M1b (PRs #31–#41). No game behavior changes.

## 1. Goal

Apply the CLAUDE.md code-style rules to what M1b added. The review found little dead code; most items are fields nothing reads and text that no longer matches the design.

## 2. Changes

### 2.1 Remove unused fields

| Item | Why |
| --- | --- |
| `PartDef.actions_per_round` | Validated but never read. Parts act once per round; extra actions come with a boss that needs them |
| `ContentDef.tags` | No content or game code reads it; only validation and fixtures set it. Remove the field, its validation, its test case in `test_data_defs.gd`, and the `tags` lines in fixtures |

### 2.2 Strings: Korean only for now

`strings.csv` has an `en` column that is filled for about half the rows with working names generated from IDs, and `strings.en.translation` is not in the project's translation list. Remove the `en` column and `strings.en.translation`, keep `ko`. English comes back when localization starts.

### 2.3 One trigger-rebuild entry point

`CombatSession` rebuilds status, gauge and card triggers in two places with two different lists (setup calls two, load calls three). Add one private `_rebuild_triggers()` that calls all three and use it in both places. Behavior does not change (setup has no installed cards yet).

### 2.4 Stale design text

`docs/design-summary.md` still describes design doc v0.4 parts. Replace these lines (Korean, as given):

- Line "아군과 적 부위는 라운드당 무조건 1행동. 보스는 행동 수 변동 가능." → "아군은 라운드당 1행동. 적 부위는 라운드당 최소 1행동."
- The "부위 파괴" block (from "적 부위마다 개별 체력과 행동" to the end of "제안된 안") →
  - "별도 본체 없음. 적은 부위들로 구성되고 체력 하나를 공유함. 어느 부위에 준 피해든 전체 체력에서 깎임."
  - "부위마다 경직치가 있고, 부위에 준 피해는 같은 수치로 경직치도 깎음. 경직치 0이면 파괴."
  - "파괴 결과는 보스마다 정함: 일시 무력화 또는 영구 약화. 부위는 없어지지 않음."
  - "경직치 합 > 전체 체력이라 모든 부위를 부술 수 없음. 어디부터 부술지가 선택."
  - "예고와 기한은 타임라인에 표시."

### 2.5 Keep (reviewed, still needed)

- `EventLog.load_array`: test-only, but the determinism test needs it (same as after M1a).
- `CardDef.rarity`, `CardDef.keywords`: content data for the reward screen and card text later.
- Separate `card.play` and `banner.activate` commands: the screen routes an installed banner to `banner.activate`; merging them is a design question, not cleanup.
- Old specs that mention removed APIs: history docs, left as they are.

### 2.6 Known gaps (not cleanup; note only)

Leave these alone; they are design decisions for after the M1 playtest:
- Card triggers have no owner filter.
- Gauge gains from damage drop the remainder per hit ("1 per 10").
- Chain hits rolled onto a target that dies earlier in the same card are lost.

## 3. Completion criteria

1. Every item in 2.1–2.4 done; nothing outside this list changed.
2. Full test suite passes; replay and determinism tests pass unchanged.
3. `tools/lint.ps1` passes; CI passes on the PR.
4. F5 combat still starts and plays (quick check).

## 4. Boundaries

- **Never:** change game behavior, rename public APIs not listed here, or improve code outside this list in the same PR. Note other findings in the PR description instead.
