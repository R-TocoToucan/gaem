class_name DeckState
extends RefCounted
## One ally's cards. Piles hold card instance IDs; `cards` maps instance ID -> card ID.

var draw_pile: Array[int] = []
var hand: Array[int] = []
var discard: Array[int] = []
var cards: Dictionary[int, StringName] = {}
## Persistent cards already played: out of the deck cycle until combat ends.
var exiled: Array[int] = []
## Installed banners (still in hand): {instance, round installed}.
var banners: Array[Dictionary] = []


func to_dict() -> Dictionary:
	var card_ids: Dictionary = {}
	for instance: int in cards:
		card_ids[instance] = String(cards[instance])
	return {
		"draw_pile": draw_pile.duplicate(),
		"hand": hand.duplicate(),
		"discard": discard.duplicate(),
		"cards": card_ids,
		"exiled": exiled.duplicate(),
		"banners": banners.duplicate(true),
	}


func load_dict(d: Dictionary) -> void:
	draw_pile.assign(d["draw_pile"])
	hand.assign(d["hand"])
	discard.assign(d["discard"])
	exiled.assign(d["exiled"])
	banners.assign(d["banners"].duplicate(true))
	cards.clear()
	for instance: int in d["cards"]:
		cards[instance] = StringName(d["cards"][instance])
