class_name ChainHits
extends RefCounted
## Rolls the extra hits of a card's `chain` effect once, before its effects run, so every effect of
## the card (damage and statuses alike) sees the same targets.


## Fills session.play.chain_hits from the first effect with chain > 0 (enemy-target RNG stream).
static func roll(session: CombatSession, effects: Array[EffectSpec]) -> void:
	var count: int = 0
	for spec: EffectSpec in effects:
		if spec.chain > 0:
			count = spec.chain
			break
	var chosen: Dictionary = session.play.chosen
	if count == 0 or chosen.is_empty():
		return
	var parts: Array[Dictionary] = EffectTargets.resolve(
		session.state, EffectTargets.ALL_ENEMIES, {}, {}
	)
	var stream: RngStream = session.rng.stream(RngStreams.COMBAT)
	var seen: Array[Dictionary] = [chosen]
	for i: int in count:
		var pick: Dictionary = parts[stream.pick_index(parts.size())]
		session.play.chain_hits.append({"target": pick, "repeat": seen.has(pick)})
		seen.append(pick)
