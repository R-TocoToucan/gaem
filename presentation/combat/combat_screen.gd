extends Control
## Text-and-rectangles combat screen. Reads session state to draw and submits commands through the
## controller hub; it never changes core state itself.

const PAUSE_OVERLAY: PackedScene = preload("res://presentation/screens/pause_overlay.tscn")
const CARD_ACTIONS: Array[StringName] = [
	InputActions.CARD_1,
	InputActions.CARD_2,
	InputActions.CARD_3,
	InputActions.CARD_4,
	InputActions.CARD_5,
	InputActions.CARD_6,
	InputActions.CARD_7,
	InputActions.CARD_8,
	InputActions.CARD_9,
]
const CONFIG: PresentationConfig = preload("res://presentation/combat/presentation.tres")
const DIMMED: Color = Color(1, 1, 1, 0.35)
const HIGHLIGHT: Color = Color(1.0, 0.9, 0.5)

var _session: CombatSession
var _registry: ContentRegistry
var _hub: ControllerHub
## Instance ID of the selected hand card, or -1.
var _selected: int = -1
var _refresh_queued: bool = false
var _playback: CombatPlayback = CombatPlayback.new()
## Floating numbers live here, above the panels (which are rebuilt on every redraw).
var _floats: Control = Control.new()
## Unit panels of the last redraw, by CombatPlayback.unit_key.
var _panels: Dictionary[String, Control] = {}

@onready var _round_label: Label = $Margin/Root/TopBar/RoundLabel
@onready var _field_label: Label = $Margin/Root/TopBar/FieldGaugeLabel
@onready var _speed_label: Label = $Margin/Root/TopBar/SpeedLabel
@onready var _seed_label: Label = $Margin/Root/TopBar/SeedLabel
@onready var _enemy_row: HBoxContainer = $Margin/Root/EnemyRow
@onready var _timeline_title: Label = $Margin/Root/TimelineTitle
@onready var _timeline_row: HBoxContainer = $Margin/Root/TimelineRow
@onready var _ally_row: HBoxContainer = $Margin/Root/AllyRow
@onready var _hand_row: HBoxContainer = $Margin/Root/HandRow
@onready var _end_turn: Button = $Margin/Root/BottomBar/EndTurn
@onready var _banner: Control = $Banner
@onready var _result_label: Label = $Banner/Panel/Box/ResultLabel
@onready var _to_title: Button = $Banner/Panel/Box/ToTitle


func _ready() -> void:
	_registry = ContentRegistry.new()
	_registry.load_dir("res://data")
	_timeline_title.text = Loc.text("UI_COMBAT_TIMELINE")
	_floats.set_anchors_preset(Control.PRESET_FULL_RECT)
	_floats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_floats)
	add_child(_playback)
	_playback.speed = Settings.playback_speed
	_playback.beat_started.connect(_show_beat)
	_playback.event_finished.connect(_queue_refresh)
	_playback.drained.connect(_queue_refresh)
	_end_turn.pressed.connect(_on_end_turn_pressed)
	_to_title.pressed.connect(_on_to_title_pressed)
	_start_encounter(
		EncounterSetup.DEFAULT_ID if PartyDecks.encounter_id.is_empty() else PartyDecks.encounter_id
	)


## Starts a fresh combat; also the debug console's `encounter` command. Returns a message.
func _start_encounter(encounter_id: StringName) -> String:
	if not _registry.has(encounter_id) or _registry.get_def(encounter_id) is not EncounterDef:
		return "unknown encounter: %s" % encounter_id
	if _session != null:
		_session.proc.bus.unsubscribe(_on_event)
	var run_seed: int = randi()
	PartyDecks.encounter_id = encounter_id
	_session = EncounterSetup.create_session(run_seed, _registry, encounter_id, PartyDecks.decks)
	var slots: SlotTable = SlotTable.new()
	for ally: AllyState in _session.state.allies:
		slots.set_slot(ally.slot, ControllerKinds.LOCAL, 0)
	_hub = ControllerHub.new(_session.proc, slots)
	_session.proc.bus.subscribe(_on_event)
	_playback.setup(_session, CONFIG)
	for child: Node in _floats.get_children():
		child.queue_free()
	_selected = -1
	_seed_label.text = Loc.text("UI_COMBAT_SEED", {"seed": run_seed})
	_banner.visible = false
	var overlay: Node = Router.debug_overlay()
	if overlay != null:
		overlay.set_session(
			_session,
			EncounterSetup.create_session.bind(
				_registry, encounter_id, PartyDecks.decks.duplicate()
			),
			_start_encounter
		)
	_session.proc.submit(GameCommand.new(CommandTypes.COMBAT_BEGIN, -1, {}))
	_session.proc.process_pending()
	_queue_refresh()
	return "started %s (seed %d)" % [encounter_id, run_seed]


func _exit_tree() -> void:
	# The bus would keep this node (and the session) alive through the callable.
	if _session != null:
		_session.proc.bus.unsubscribe(_on_event)
	var overlay: Node = Router.debug_overlay()
	if overlay != null:
		overlay.set_session(null)


func _unhandled_input(event: InputEvent) -> void:
	for i: int in CARD_ACTIONS.size():
		if event.is_action_pressed(CARD_ACTIONS[i]):
			get_viewport().set_input_as_handled()
			_select_card(i)
			return
	if event.is_action_pressed(InputActions.PLAYBACK_SPEED):
		get_viewport().set_input_as_handled()
		_cycle_speed()
		return
	if event.is_action_pressed(InputActions.PLAYBACK_SKIP):
		get_viewport().set_input_as_handled()
		_playback.skip()
		return
	if event.is_action_pressed(InputActions.END_TURN):
		get_viewport().set_input_as_handled()
		_on_end_turn_pressed()
		return
	if event.is_action_pressed(InputActions.CANCEL) and _selected >= 0:
		get_viewport().set_input_as_handled()
		_selected = -1
		_queue_refresh()
		return
	if event.is_action_pressed(InputActions.PAUSE):
		get_viewport().set_input_as_handled()
		add_child(PAUSE_OVERLAY.instantiate())
		get_tree().paused = true


func _on_event(event: GameEvent) -> void:
	if CombatBeats.is_queued(event.type):
		_playback.enqueue(event)
	_queue_refresh()


func _cycle_speed() -> void:
	var speeds: Array[int] = Settings.PLAYBACK_SPEEDS
	Settings.playback_speed = speeds[(speeds.find(Settings.playback_speed) + 1) % speeds.size()]
	_playback.speed = Settings.playback_speed
	Settings.save_settings()
	_queue_refresh()


func _queue_refresh() -> void:
	if not _refresh_queued:
		_refresh_queued = true
		_refresh.call_deferred()


# --- input -> commands ---


func _active() -> bool:
	return (
		_session.state.phase == CombatState.PHASE_ACTIONS and not _session.state.current.is_empty()
	)


## True when the player may act: it is an ally's turn and no beat is still playing.
func _can_act() -> bool:
	return _active() and not _playback.busy()


func _current_ally() -> AllyState:
	return UnitRef.unit_state(_session.state, _session.state.current)


func _select_card(index: int) -> void:
	if not _can_act():
		return
	var hand: Array[int] = _current_ally().deck.hand
	if index >= hand.size():
		return
	var instance: int = hand[index]
	var card: CardDef = _card_of(instance)
	if not _available(instance):
		return
	if card.target_kind == EffectTargets.KIND_NONE:
		_play(instance, {})
	else:
		_selected = instance
		_queue_refresh()


func _on_unit_input(event: InputEvent, ref: Dictionary) -> void:
	if not event.is_action_pressed(InputActions.CONFIRM) or _selected < 0 or not _can_act():
		return
	var card: CardDef = _card_of(_selected)
	if CardPlay.is_valid_target(_session.state, card.target_kind, ref):
		_play(_selected, ref)


## An installed banner stays in hand; playing it again means activating it.
func _play(instance: int, target: Dictionary) -> void:
	_selected = -1
	var slot: int = _session.state.current["slot"]
	var type: StringName = (
		CommandTypes.BANNER_ACTIVATE if _installed(instance) else CommandTypes.CARD_PLAY
	)
	_submit(GameCommand.new(type, slot, {"instance": instance, "target": target}))


func _installed(instance: int) -> bool:
	return Banners.installed_round(_current_ally(), instance) >= 0


## Enough energy and, for an installed banner, not the round it was installed in.
func _available(instance: int) -> bool:
	var ally: AllyState = _current_ally()
	var card: CardDef = _card_of(instance)
	if not _installed(instance):
		return ally.energy >= card.cost
	return (
		ally.energy >= card.active_cost
		and Banners.installed_round(ally, instance) != _session.state.round
	)


func _on_end_turn_pressed() -> void:
	if _can_act():
		_selected = -1
		_submit(GameCommand.new(CommandTypes.TURN_END, _session.state.current["slot"], {}))


func _submit(cmd: GameCommand) -> void:
	if _hub.submit_local(cmd):
		_session.proc.process_pending()
	_queue_refresh()


func _on_to_title_pressed() -> void:
	if _session.state.phase == CombatState.PHASE_WON:
		PartyDecks.pending = RewardOffer.for_party(_session)
		Router.go_to(Router.REWARD)
	else:
		Router.go_to(Router.TITLE)


func _card_of(instance: int) -> CardDef:
	return _registry.get_def(_current_ally().deck.cards[instance])


# --- drawing ---


func _refresh() -> void:
	_refresh_queued = false
	if not is_inside_tree():
		return
	var state: CombatState = _session.state
	if _selected >= 0 and (not _active() or not _current_ally().deck.hand.has(_selected)):
		_selected = -1
	_panels.clear()
	_round_label.text = Loc.text("UI_COMBAT_ROUND", {"round": state.round})
	_draw_field_gauges()
	_draw_enemies()
	_draw_timeline()
	_draw_allies()
	_draw_hand()
	_end_turn.text = Loc.text("UI_COMBAT_END_TURN")
	_end_turn.disabled = not _can_act()
	_speed_label.text = (
		"  "
		. join(
			[
				Loc.text(
					"UI_COMBAT_SPEED",
					{"speed": _playback.speed, "key": _key_text(InputActions.PLAYBACK_SPEED)}
				),
				Loc.text("UI_COMBAT_SKIP", {"key": _key_text(InputActions.PLAYBACK_SKIP)}),
			]
		)
	)
	var over: bool = (
		(state.phase == CombatState.PHASE_WON or state.phase == CombatState.PHASE_LOST)
		and not _playback.busy()
	)
	_banner.visible = over
	if over:
		_result_label.text = Loc.text(
			"UI_COMBAT_WON" if state.phase == CombatState.PHASE_WON else "UI_COMBAT_LOST"
		)
		_to_title.text = Loc.text(
			"UI_COMBAT_TO_REWARD" if state.phase == CombatState.PHASE_WON else "UI_COMBAT_TO_TITLE"
		)


## The first key bound to `action`, as the player's keymap shows it.
func _key_text(action: StringName) -> String:
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventKey:
			return (event as InputEventKey).as_text_physical_keycode()
	return ""


func _clear(row: Control) -> void:
	for child: Node in row.get_children():
		row.remove_child(child)
		child.queue_free()


## The battlefield gauges, one `name value/max` each.
func _draw_field_gauges() -> void:
	var parts: Array[String] = []
	for attribute: ContentDef in _registry.all_of(&"attribute"):
		var gauge: GaugeDef = _registry.get_def((attribute as AttributeDef).gauge)
		var args: Dictionary = {
			"name": Loc.text(attribute.name_key()),
			"value": _session.state.field_gauges.get(String(gauge.id), 0),
			"max": gauge.max_value,
		}
		parts.append(Loc.text("UI_COMBAT_FIELD_GAUGE", args))
	_field_label.text = "  ".join(parts)


func _draw_enemies() -> void:
	_clear(_enemy_row)
	for e: EnemyState in _session.state.enemies:
		for i: int in e.parts.size():
			var part: PartState = e.parts[i]
			var ref: Dictionary = UnitRef.enemy_part(e.index, i)
			var lines: PackedStringArray = [CombatText.unit_name(_session, ref), _vitals(e, i)]
			if e.hp + _playback.hp_lag(ref) <= 0:
				lines.append(Loc.text("UI_COMBAT_DOWN"))
			else:
				var intent: String = CombatText.intent_text(_session, ref)
				if not intent.is_empty():
					lines.append(intent)
			_enemy_row.add_child(_unit_panel("\n".join(lines), ref, false))


func _draw_allies() -> void:
	_clear(_ally_row)
	for a: AllyState in _session.state.allies:
		var ref: Dictionary = UnitRef.ally(a.slot)
		var lines: PackedStringArray = [CombatText.unit_name(_session, ref), _ally_vitals(a)]
		lines.append(Loc.text("UI_COMBAT_ENERGY", {"amount": a.energy}))
		if a.hp + _playback.hp_lag(ref) <= 0:
			lines.append(Loc.text("UI_COMBAT_DOWN"))
		var acting: bool = _active() and _session.state.current == ref
		_ally_row.add_child(_unit_panel("\n".join(lines), ref, acting))


## Shared enemy HP and the part's own shield and stagger.
## Numbers are the final state plus what the queued events have not yet taken off.
func _vitals(e: EnemyState, part_index: int) -> String:
	var part: PartState = e.parts[part_index]
	var ref: Dictionary = UnitRef.enemy_part(e.index, part_index)
	var text: String = Loc.text(
		"UI_COMBAT_HP", {"hp": e.hp + _playback.hp_lag(ref), "max": e.max_hp}
	)
	var shield: int = part.shield + _playback.shield_lag(ref)
	if shield > 0:
		text += "  " + Loc.text("UI_COMBAT_SHIELD", {"amount": shield})
	var stagger: String = Loc.text(
		"UI_COMBAT_STAGGER",
		{"stagger": part.stagger + _playback.stagger_lag(ref), "max": part.max_stagger}
	)
	if part.broken:
		stagger += " " + Loc.text("UI_COMBAT_BROKEN")
	return "\n".join([text, stagger])


func _ally_vitals(unit: AllyState) -> String:
	var ref: Dictionary = UnitRef.ally(unit.slot)
	var text: String = Loc.text(
		"UI_COMBAT_HP", {"hp": unit.hp + _playback.hp_lag(ref), "max": unit.max_hp}
	)
	var shield: int = unit.shield + _playback.shield_lag(ref)
	if shield > 0:
		text += "  " + Loc.text("UI_COMBAT_SHIELD", {"amount": shield})
	return text


func _draw_timeline() -> void:
	_clear(_timeline_row)
	var order: Array[Dictionary] = []
	if _active():
		order.append(_session.state.current)
	order.append_array(_session.state.timeline)
	for ref: Dictionary in order:
		var chip: Label = Label.new()
		chip.text = Loc.text(
			"UI_COMBAT_UNIT_SPEED",
			{
				"name": CombatText.unit_name(_session, ref),
				"speed": UnitRef.speed(_session.state, ref)
			}
		)
		if ref == _session.state.current:
			chip.modulate = HIGHLIGHT
		_timeline_row.add_child(chip)


func _draw_hand() -> void:
	_clear(_hand_row)
	if not _active():
		return
	var ally: AllyState = _current_ally()
	for i: int in ally.deck.hand.size():
		var instance: int = ally.deck.hand[i]
		var card: CardDef = _card_of(instance)
		var button: Button = Button.new()
		button.text = (
			CombatText.banner_text(card) if _installed(instance) else CombatText.card_text(card)
		)
		button.disabled = not _available(instance) or _playback.busy()
		if instance == _selected:
			button.modulate = HIGHLIGHT
		button.pressed.connect(_select_card.bind(i))
		_hand_row.add_child(button)


## A clickable unit rectangle. While a card is waiting for a target, valid targets stand out and
## everything else is dimmed.
func _unit_panel(text: String, ref: Dictionary, acting: bool) -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(300, 150)
	var label: Label = Label.new()
	label.text = text
	panel.add_child(label)
	if _selected >= 0:
		var card: CardDef = _card_of(_selected)
		if card.target_kind == EffectTargets.KIND_NONE:
			pass
		elif CardPlay.is_valid_target(_session.state, card.target_kind, ref):
			panel.modulate = HIGHLIGHT
		else:
			panel.modulate = DIMMED
	elif acting:
		panel.modulate = HIGHLIGHT
	elif UnitRef.is_down(_session.state, ref):
		panel.modulate = DIMMED
	panel.gui_input.connect(_on_unit_input.bind(ref))
	_panels[CombatPlayback.unit_key(ref)] = panel
	return panel


# --- playback beats ---


func _show_beat(beat: Dictionary) -> void:
	var origin: Vector2 = get_global_rect().get_center()
	var panel: Control = null
	if beat["anchor"] == CombatBeats.ANCHOR_FIELD:
		origin = _field_label.get_global_rect().get_center()
	elif beat["anchor"] == CombatBeats.ANCHOR_UNIT:
		panel = _panels.get(CombatPlayback.unit_key(beat["unit"]))
		if panel != null:
			var rect: Rect2 = panel.get_global_rect()
			origin = Vector2(rect.get_center().x, rect.position.y)
	var floats: Array[Dictionary] = beat["floats"]
	for i: int in floats.size():
		var shift: float = (i - (floats.size() - 1) / 2.0) * CONFIG.float_spread
		_float(floats[i], origin + Vector2(shift, 0.0))
	if beat["flash"] and panel != null:
		var tween: Tween = panel.create_tween().set_speed_scale(_playback.speed)
		tween.tween_property(panel, "self_modulate", CONFIG.flash_color, CONFIG.flash_seconds / 2)
		tween.tween_property(panel, "self_modulate", Color.WHITE, CONFIG.flash_seconds / 2)


## A label that rises and fades over the target, then frees itself.
func _float(entry: Dictionary, origin: Vector2) -> void:
	var label: Label = Label.new()
	label.text = entry["text"]
	label.modulate = entry["color"]
	label.add_theme_font_size_override("font_size", CONFIG.float_font_size)
	_floats.add_child(label)
	label.global_position = origin - label.size / 2.0
	var tween: Tween = label.create_tween().set_speed_scale(_playback.speed).set_parallel(true)
	tween.tween_property(
		label, "position:y", label.position.y - CONFIG.float_distance, CONFIG.float_seconds
	)
	tween.tween_property(label, "modulate:a", 0.0, CONFIG.float_seconds)
	tween.chain().tween_callback(label.queue_free)
