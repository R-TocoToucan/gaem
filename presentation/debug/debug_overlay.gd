extends CanvasLayer
## Developer console and live event log. Created by Router in debug builds only.
## Plain English literals are allowed here (debug UI is not player-facing).

const MAX_EVENT_LINES: int = 200

var console: DebugConsole = DebugConsole.new()

var _event_lines: Array[String] = []
var _event_types: Array[String] = []
var _subscribed_to: EventBus = null

@onready var _panel: Control = $Panel
@onready var _output: RichTextLabel = $Panel/Margin/Columns/ConsoleColumn/Output
@onready var _line: LineEdit = $Panel/Margin/Columns/ConsoleColumn/Input
@onready var _filter: LineEdit = $Panel/Margin/Columns/EventColumn/Filter
@onready var _events: RichTextLabel = $Panel/Margin/Columns/EventColumn/Events


func _ready() -> void:
	_panel.visible = false
	_line.text_submitted.connect(_on_input_submitted)
	_filter.text_changed.connect(_on_filter_changed)


## Point the tools at a session (null detaches). `factory` is func(seed: int) -> DebuggableSession;
## `encounter_starter` is func(encounter_id: StringName) -> String (the screen restarts itself).
func set_session(
	session: DebuggableSession,
	factory: Callable = Callable(),
	encounter_starter: Callable = Callable()
) -> void:
	if _subscribed_to != null:
		_subscribed_to.unsubscribe(_on_event)
		_subscribed_to = null
	console.session = session
	console.session_factory = factory
	console.encounter_starter = encounter_starter
	_event_lines.clear()
	_event_types.clear()
	if session != null:
		_subscribed_to = session.processor().bus
		_subscribed_to.subscribe(_on_event)
	_refresh_events()


# _input, not _unhandled_input: a focused LineEdit would otherwise type the backquote itself.
func _input(event: InputEvent) -> void:
	if event.is_action_pressed(InputActions.DEBUG_CONSOLE):
		get_viewport().set_input_as_handled()
		_panel.visible = not _panel.visible
		if _panel.visible:
			_line.grab_focus()
		else:
			_line.release_focus()


func _on_input_submitted(line: String) -> void:
	_line.clear()
	_output.append_text("> %s\n%s\n" % [line, console.execute(line)])


func _on_event(event: GameEvent) -> void:
	_event_lines.append("%d %s %s" % [event.seq, event.type, JSON.stringify(event.payload)])
	_event_types.append(String(event.type))
	if _event_lines.size() > MAX_EVENT_LINES:
		_event_lines.pop_front()
		_event_types.pop_front()
	_refresh_events()


func _on_filter_changed(_text: String) -> void:
	_refresh_events()


func _refresh_events() -> void:
	var wanted: String = _filter.text.strip_edges()
	var shown: PackedStringArray = []
	for i: int in _event_lines.size():
		if wanted.is_empty() or _event_types[i].contains(wanted):
			shown.append(_event_lines[i])
	_events.clear()
	_events.append_text("\n".join(shown))
	_events.scroll_to_line(_events.get_line_count())
