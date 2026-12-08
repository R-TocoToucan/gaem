class_name UnitRef
extends RefCounted
## A unit as plain data, so it can go in events, commands, and saves.
## Ally: {side: "ally", slot}. Enemy part: {side: "enemy", enemy: index, part: index}.

const ALLY: String = "ally"
const ENEMY: String = "enemy"


static func ally(slot: int) -> Dictionary:
	return {"side": ALLY, "slot": slot}


static func enemy_part(enemy_index: int, part_index: int) -> Dictionary:
	return {"side": ENEMY, "enemy": enemy_index, "part": part_index}


static func is_ally(ref: Dictionary) -> bool:
	return ref["side"] == ALLY


static func same(a: Dictionary, b: Dictionary) -> bool:
	return a == b


## The AllyState or PartState behind the ref.
static func unit_state(state: CombatState, ref: Dictionary) -> Object:
	if is_ally(ref):
		for a: AllyState in state.allies:
			if a.slot == ref["slot"]:
				return a
		assert(false, "unit_state: no ally in slot %d" % ref["slot"])
		return null
	return state.enemies[ref["enemy"]].parts[ref["part"]]


## Who holds the unit's HP: the ally itself, or the enemy a part belongs to (shared HP).
static func hp_holder(state: CombatState, ref: Dictionary) -> Object:
	if is_ally(ref):
		return unit_state(state, ref)
	return state.enemies[ref["enemy"]]


static func hp(state: CombatState, ref: Dictionary) -> int:
	return hp_holder(state, ref).hp


## A unit at 0 HP is down and skipped (an enemy's parts are down when the enemy is).
static func is_down(state: CombatState, ref: Dictionary) -> bool:
	return hp(state, ref) <= 0


static func speed(state: CombatState, ref: Dictionary) -> int:
	return unit_state(state, ref).speed
