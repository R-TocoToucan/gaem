class_name EffectTargets
extends RefCounted
## Target names used by EffectSpec.target and CardDef.target_kind.

const CHOSEN: StringName = &"chosen"
const SELF: StringName = &"self"
const ALL_ENEMIES: StringName = &"all_enemies"
const ALL_ALLIES: StringName = &"all_allies"
const ALL: Array[StringName] = [CHOSEN, SELF, ALL_ENEMIES, ALL_ALLIES]

## CardDef.target_kind values.
const KIND_NONE: StringName = &"none"
const KIND_ALLY: StringName = &"ally"
const KIND_ENEMY: StringName = &"enemy"
const KINDS: Array[StringName] = [KIND_NONE, KIND_ALLY, KIND_ENEMY]


## Unit refs a spec applies to, in a fixed order (allies by slot, enemy parts by enemy then part).
## `chosen` is the card's chosen target (empty when the card has none).
static func resolve(
	state: CombatState, target: StringName, source: Dictionary, chosen: Dictionary
) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	match target:
		CHOSEN:
			if not chosen.is_empty():
				out.append(chosen)
		SELF:
			out.append(source)
		ALL_ENEMIES:
			for e: EnemyState in state.enemies:
				for i: int in e.parts.size():
					if e.parts[i].hp > 0:
						out.append(UnitRef.enemy_part(e.index, i))
		ALL_ALLIES:
			for a: AllyState in state.allies:
				if a.hp > 0:
					out.append(UnitRef.ally(a.slot))
	return out
