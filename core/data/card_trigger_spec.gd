class_name CardTriggerSpec
extends Resource
## A reaction a persistent card or an installed banner has: when `listens_to` happens (and the
## condition holds), the effects run for the card's owner. Stored as a sub-resource.

## A result event type, such as EventTypes.ROUND_ENDED.
@export var listens_to: StringName = &""
@export var condition: ConditionSpec
@export var effects: Array[EffectSpec] = []
