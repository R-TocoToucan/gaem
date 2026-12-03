class_name EffectSpec
extends Resource
## One effect of a card, stored as a sub-resource inside the card's .tres. Integers only.

## One of EffectLibrary.OPS.
@export var op: StringName = &""
@export var amount: int = 0
## chosen, self, all_enemies, or all_allies (see EffectTargets).
@export var target: StringName = &""
