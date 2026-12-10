# Spec: combat-presentation, minimal (M1b-2b)

> Status: Draft. Parent: spec/architecture.md v0.3 (combat-presentation). Requires: M1b-1. Rules: ADR-001 (presentation only; core untouched).

## 1. Goal

Make combat readable without assets: show what each event did, in order, at a speed the player controls. Text and rectangles only. No sprites, no audio files, no particles.

No tests (UI). Check by running. Core and determinism must not change.

## 2. Playback

- The combat screen keeps a playback queue. Core events are appended as they arrive; core state is already final.
- While the queue is playing, player input for card play, banner activation and end turn is locked (pause and the debug console still work).
- Each event type maps to one beat. Beats run one after another:

| Event | Beat |
| --- | --- |
| `damage.dealt` | Floating number over the target (blocked part shown separately), target panel flash |
| `shield.gained`, `healed` | Floating number in its own color |
| `status.applied`, `status.removed` | Short text over the target (status name key) |
| `part.broken`, `part.recovered`, `unit.down`, `last_stand.used`, `enemy.summoned`, `enemy.action_canceled` | Callout text over the target or screen center |
| `gauge.tier_crossed`, `gauge.maxed` | Callout text near the gauge |
| Other events | No beat |

- The screen panels redraw at the end of each beat that changes numbers, so HP and stagger visibly step down with the numbers.
- Hit-stop: a short freeze after a `damage.dealt` whose amount is at least `hitstop_min_percent`% of the target's max HP.

## 3. Speed

- Playback speed ×1, ×2, ×4, and skip (empty the queue at once, redraw final state).
- Two new input actions: cycle speed, skip. Speed is saved in settings (`app/settings.gd`); default ×1.
- All timings (beat duration, float distance, flash time, hit-stop time and threshold) are in one presentation config resource, not in code.

## 4. Completion criteria

1. Every sample encounter plays with readable beats at ×1 and finishes correctly with skip.
2. Replay and determinism tests unchanged and passing; no file under `core/` changed.
3. Lint and CI pass; docs/MAP.md updated.

## 5. Boundaries

- **Never:** read or change core state from a beat other than to redraw; time APIs in `core/`.
- **Ask first:** adding a beat type not in the table.
