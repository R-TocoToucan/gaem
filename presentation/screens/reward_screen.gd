extends Control
## Text-and-rectangles reward screen (stand-in): per character, pick an offered card and the deck
## card it replaces, or skip. Offers come from core (PartyDecks.pending); this only collects choices.

const HIGHLIGHT: Color = Color(1.0, 0.9, 0.5)

var _registry: ContentRegistry
## Per column: {offer: index into offers or -1, replace: index into deck or -1}.
var _choices: Array[Dictionary] = []
var _columns: HBoxContainer = HBoxContainer.new()


func _ready() -> void:
	_registry = ContentRegistry.new()
	_registry.load_dir("res://data")
	for _entry: Dictionary in PartyDecks.pending:
		_choices.append({"offer": -1, "replace": -1})
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	add_child(margin)
	var root: VBoxContainer = VBoxContainer.new()
	margin.add_child(root)
	var title: Label = Label.new()
	title.text = Loc.text("UI_REWARD_TITLE")
	root.add_child(title)
	_columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(_columns)
	var next: Button = Button.new()
	next.text = Loc.text("UI_REWARD_NEXT")
	next.pressed.connect(_on_next_pressed)
	root.add_child(next)
	_redraw()


func _redraw() -> void:
	for child: Node in _columns.get_children():
		_columns.remove_child(child)
		child.queue_free()
	for i: int in PartyDecks.pending.size():
		_columns.add_child(_column(i))


func _column(index: int) -> VBoxContainer:
	var entry: Dictionary = PartyDecks.pending[index]
	var choice: Dictionary = _choices[index]
	var deck: Array[StringName] = entry["deck"]
	var offers: Array[StringName] = entry["offers"]
	var column: VBoxContainer = VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var name_label: Label = Label.new()
	name_label.text = Loc.text(ContentDef.name_key_of(entry["character"]))
	column.add_child(name_label)
	var offers_label: Label = Label.new()
	offers_label.text = Loc.text(
		"UI_REWARD_OFFERS" if not offers.is_empty() else "UI_REWARD_NO_OFFERS"
	)
	column.add_child(offers_label)
	for i: int in offers.size():
		var button: Button = _card_button(offers[i], i == choice["offer"])
		button.pressed.connect(_on_offer_pressed.bind(index, i))
		column.add_child(button)
	var deck_label: Label = Label.new()
	deck_label.text = Loc.text("UI_REWARD_DECK")
	column.add_child(deck_label)
	for i: int in deck.size():
		var button: Button = _card_button(deck[i], i == choice["replace"])
		button.disabled = (
			choice["offer"] < 0
			or not RewardOffer.can_swap(_registry, deck, i, offers[choice["offer"]])
		)
		button.pressed.connect(_on_deck_pressed.bind(index, i))
		column.add_child(button)
	var skip: Button = Button.new()
	skip.text = Loc.text("UI_REWARD_SKIP")
	skip.pressed.connect(_on_skip_pressed.bind(index))
	column.add_child(skip)
	return column


func _card_button(card_id: StringName, selected: bool) -> Button:
	var button: Button = Button.new()
	button.text = CombatText.card_text(_registry.get_def(card_id))
	if selected:
		button.modulate = HIGHLIGHT
	return button


func _on_offer_pressed(column: int, offer: int) -> void:
	_choices[column] = {"offer": offer, "replace": -1}
	_redraw()


func _on_deck_pressed(column: int, deck_index: int) -> void:
	_choices[column]["replace"] = deck_index
	_redraw()


func _on_skip_pressed(column: int) -> void:
	_choices[column] = {"offer": -1, "replace": -1}
	_redraw()


## A column with both an offer and a card to replace changes its deck; any other is a skip.
func _on_next_pressed() -> void:
	for i: int in PartyDecks.pending.size():
		var entry: Dictionary = PartyDecks.pending[i]
		var choice: Dictionary = _choices[i]
		var deck: Array[StringName] = entry["deck"]
		var offers: Array[StringName] = entry["offers"]
		if choice["offer"] >= 0 and choice["replace"] >= 0:
			deck = RewardOffer.swap(deck, choice["replace"], offers[choice["offer"]])
		PartyDecks.decks[entry["slot"]] = deck
	PartyDecks.pending = []
	Router.go_to(Router.COMBAT)
