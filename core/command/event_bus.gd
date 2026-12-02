class_name EventBus
extends RefCounted
## Listener list (no signals in core, ADR-001). Called in subscription order.
## Listeners must not change core state directly; they submit commands instead.

var _listeners: Array[Callable] = []


func subscribe(listener: Callable) -> void:
	assert(not _listeners.has(listener), "listener already subscribed")
	_listeners.append(listener)


func unsubscribe(listener: Callable) -> void:
	_listeners.erase(listener)


func publish(event: GameEvent) -> void:
	# Iterate a copy so a listener may unsubscribe during delivery.
	for listener: Callable in _listeners.duplicate():
		listener.call(event)
