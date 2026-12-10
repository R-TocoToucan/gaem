class_name CardTrigger
extends Trigger
## One CardTriggerSpec of a persistent card or an installed banner. Registered when the card is
## played or installed and rebuilt on load, never saved.

var _state: CombatState
var _registry: ContentRegistry
var _play: CardPlayState
var _spec: CardTriggerSpec


func _init(
	state: CombatState,
	registry: ContentRegistry,
	play: CardPlayState,
	owner: Dictionary,
	spec: CardTriggerSpec
) -> void:
	_state = state
	_registry = registry
	_play = play
	_spec = spec
	source = owner
	listens_to = spec.listens_to


func react(_event: Dictionary) -> Array[QueuedEffect]:
	var out: Array[QueuedEffect] = []
	if UnitRef.unit_state(_state, source).hp <= 0:
		return out
	if not EffectConditions.holds(_state, _registry, _play, _spec.condition, source):
		return out
	for effect: EffectSpec in _spec.effects:
		out.append(
			QueuedEffect.new(
				effect, source, EffectTargets.resolve(_state, effect.target, source, {})
			)
		)
	return out
