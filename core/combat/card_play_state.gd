class_name CardPlayState
extends RefCounted
## What the card (or banner activation) being resolved knows. A command runs to the end before the
## next one starts, so this is never saved.

## The playing ally and the chosen target; empty outside a card.
var source: Dictionary = {}
var chosen: Dictionary = {}
## This card's own gauge gain passed a tier upward (condition tier_crossed).
var crossed: bool = false
## Extra hits rolled for `chain`: {target: unit ref, repeat: bool}.
var chain_hits: Array[Dictionary] = []


func begin(p_source: Dictionary, p_chosen: Dictionary) -> void:
	source = p_source
	chosen = p_chosen
	crossed = false
	chain_hits.clear()


func clear() -> void:
	begin({}, {})
