# ADR-003: Effect and trigger processing order

- Status: Accepted
- Date: 2026-12-03
- Related: spec/architecture.md (trigger-pipeline, before M1a-3), ADR-001, spec/m1a-cards.md

## Context

Cards apply several effects, and later keywords, statuses, equipment, relics, attributes, and environment effects will react to those effects ("when this unit takes damage, gain 5 shield"). Reactions can cause more reactions. The order must be identical on every run (ADR-001), understandable to players, and must never loop forever. The design plans environment effects to discourage infinite combos, but the engine still needs a hard stop.

## Decision

### 1. One effect queue per command

- Everything a command causes runs through one FIFO effect queue, drained before the command finishes (command-event: one command at a time).
- A card puts its effects into the queue in the order the card lists them.

### 2. Breadth-first triggers

- After each effect runs, collect the triggers that react to what it did (its result events).
- Sort the collected triggers by: priority (higher first) → source slot or enemy/part order, using the turn-order unit order (ADR-001 section 4) → registration order.
- Append their effects to the back of the queue.
- So a card's own effects all finish before reactions to them, and reactions to reactions come after that. Players read it as "the card happens, then everything that reacts to it".

### 3. Chain cap

- At most 200 effects per command. If the cap is hit, the remaining queue is dropped and `chain.capped {count}` is emitted.
- The cap is a safety net, not a design tool. Hitting it in play is a bug or a content problem, visible in the event log.

### 4. Down units

- An effect whose target is down (HP 0) when it runs is skipped, with no event. A unit that goes down mid-chain stops being a valid target for later effects in the same chain.

### 5. Validation stays in front

- Card-level checks (cost, target, turn) happen before anything enters the queue (command-event "validate first, then mutate"). Effects never reject; they apply or skip.

## Consequences

- Trigger order is predictable for players and for tests, and needs no per-effect special cases.
- Depth-first behavior ("react immediately, then continue the card") is not available. If the design later needs an interrupt-style reaction, it needs a new ADR.
- The 200 cap is a constant in code because it is an engine safety limit, not a design value.
