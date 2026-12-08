class_name CombatMigrations
extends RefCounted
## Upgrade steps for the "combat" save kind (ADR-005 section 4).


static func register(migrations: Migrations) -> void:
	migrations.register(CombatSession.SAVE_KIND, 1, _v1_to_v2)


## v1: every part had its own HP. v2: one HP per enemy (the sum) and a stagger per part
## (the old max HP), with the new break fields at their starting values.
static func _v1_to_v2(data: Dictionary) -> Dictionary:
	var out: Dictionary = data.duplicate(true)
	var round: int = out["state"]["round"]
	for enemy: Dictionary in out["state"]["enemies"]:
		var hp: int = 0
		var max_hp: int = 0
		for part: Dictionary in enemy["parts"]:
			hp += part["hp"]
			max_hp += part["max_hp"]
			part["stagger"] = part["max_hp"]
			part["max_stagger"] = part["max_hp"]
			part.erase("hp")
			part.erase("max_hp")
			part["broken"] = false
			part["permanently_broken"] = false
			part["break_rounds_left"] = 0
			part["recover_rounds_left"] = 0
			# v1 picked the action from the round number; v2 counts planned actions.
			part["cycle_index"] = round
			part["enrage_percent"] = 0
			part["modifiers"] = []
			if not part["intent"].is_empty():
				part["intent"]["broken"] = false
		enemy["hp"] = hp
		enemy["max_hp"] = max_hp
	return out
