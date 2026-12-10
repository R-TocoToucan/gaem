# Spec: reward screen, stand-in (M1b-2c)

> Status: Draft. Parent: spec/architecture.md v0.3 (reward, stand-in). Requires: M1b-1. Rules: ADR-001, ADR-002.

## 1. Goal

After a won combat, each character picks one card from its reward pool and swaps it into its deck, so reward cards can be tried in the next fight. This is a stand-in until the run structure (M2): no run save, no storage box.

Offer generation is deterministic: thorough tests for it. Screen: no tests, check by running.

## 2. Offer (core)

- `RewardOffer.make(registry, character_def, deck, rng_stream, count)`: `count` (rules data, 3) distinct card IDs from `reward_pool`, excluding cards already in the deck. Fewer if the pool runs out.
- Stream: the combat session's `REWARD` stream, after the combat ends. Same seed and same decks → same offers.
- Order: allies in slot order, one offer each. Down allies still get an offer.

## 3. Choice

- Per character: pick one offered card and choose which deck card it replaces, or skip. A skipped offer is discarded (no storage yet).
- Deck size stays `deck_size`. A banner card may not be added if the deck already holds that banner (deck rule from card-keywords).
- The result is a list of updated decks, one per character.

## 4. Flow (app and presentation)

- Party decks between fights: `app/` holds the current deck per character for the session (memory only, cleared on return to title). The first fight uses starter decks.
- Encounter setup takes an optional deck per character and uses it instead of the starter deck.
- Win → reward screen → "Next combat" starts the last started encounter again with the updated decks. Loss → result banner → title (unchanged).
- Reward screen: one column per character with the offered cards (name, cost, effect text from the string table), a deck list to pick the replaced card, and Skip. Text and rectangles only.

## 5. Tests

- `tests/unit/test_reward_offer.gd`: same seed gives the same offers; offers are distinct and exclude deck cards; a short pool returns fewer cards.
- One test: encounter setup with a given deck uses that deck.
Use fixture data.

## 6. Boundaries

- **Never:** reward logic in presentation; reward numbers in code.
- **Ask first:** saving party decks to disk (that is M2 run save).
