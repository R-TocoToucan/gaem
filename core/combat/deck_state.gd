class_name DeckState
extends RefCounted
## One ally's cards. Piles hold card instance IDs; `cards` maps instance ID -> card ID.

var draw_pile: Array[int] = []
var hand: Array[int] = []
var discard: Array[int] = []
var cards: Dictionary[int, StringName] = {}


func to_dict() -> Dictionary:
	var card_ids: Dictionary = {}
	for instance: int in cards:
		card_ids[instance] = String(cards[instance])
	return {
		"draw_pile": draw_pile.duplicate(),
		"hand": hand.duplicate(),
		"discard": discard.duplicate(),
		"cards": card_ids,
	}


func load_dict(d: Dictionary) -> void:
	draw_pile.assign(d["draw_pile"])
	hand.assign(d["hand"])
	discard.assign(d["discard"])
	cards.clear()
	for instance: int in d["cards"]:
		cards[instance] = StringName(d["cards"][instance])
