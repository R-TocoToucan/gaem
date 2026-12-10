class_name PartyDecks
extends RefCounted
## Stand-in for the run (M2): what the combat and reward screens hand to each other between
## fights. Memory only; `reset` runs when the title screen opens.

## Current deck per slot. A slot with no entry plays its starter deck.
static var decks: Dictionary[int, Array] = {}
## The last started encounter, which "Next combat" starts again. Empty = the default encounter.
static var encounter_id: StringName = &""
## The reward screen's input: RewardOffer.for_party of the combat just won.
static var pending: Array[Dictionary] = []


static func reset() -> void:
	decks = {}
	encounter_id = &""
	pending = []
