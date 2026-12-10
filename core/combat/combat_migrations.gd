class_name CombatMigrations
extends RefCounted
## Upgrade steps for the "combat" save kind (ADR-005 section 4).


static func register(migrations: Migrations) -> void:
	migrations.register(CombatSession.SAVE_KIND, 1, _v1_to_v2)
	migrations.register(CombatSession.SAVE_KIND, 2, _v2_to_v3)
	migrations.register(CombatSession.SAVE_KIND, 3, _v3_to_v4)
	migrations.register(CombatSession.SAVE_KIND, 4, _v4_to_v5)
	migrations.register(CombatSession.SAVE_KIND, 5, _v5_to_v6)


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
			part["modifiers"] = []
			if not part["intent"].is_empty():
				part["intent"]["broken"] = false
		enemy["hp"] = hp
		enemy["max_hp"] = max_hp
	return out


## v3 adds statuses (every unit and enemy), the paralysis cancel flag, and the next-round
## draw and energy penalties.
static func _v2_to_v3(data: Dictionary) -> Dictionary:
	var out: Dictionary = data.duplicate(true)
	for ally: Dictionary in out["state"]["allies"]:
		ally["statuses"] = []
		ally["draw_penalty_next_round"] = 0
		ally["energy_penalty_next_round"] = 0
	for enemy: Dictionary in out["state"]["enemies"]:
		enemy["statuses"] = []
		enemy["cancel_next_action"] = false
		for part: Dictionary in enemy["parts"]:
			part["statuses"] = []
	return out


## v4 adds gauge values, last-stand uses, and the per-round card count to every ally.
static func _v3_to_v4(data: Dictionary) -> Dictionary:
	var out: Dictionary = data.duplicate(true)
	for ally: Dictionary in out["state"]["allies"]:
		ally["gauges"] = {}
		ally["last_stand_uses"] = 0
		ally["cards_played_round"] = 0
	return out


## v5 adds exiled (persistent) cards and installed banners to every deck.
static func _v4_to_v5(data: Dictionary) -> Dictionary:
	var out: Dictionary = data.duplicate(true)
	for ally: Dictionary in out["state"]["allies"]:
		ally["deck"]["exiled"] = []
		ally["deck"]["banners"] = []
	return out


## v6 adds the battlefield gauge values.
static func _v5_to_v6(data: Dictionary) -> Dictionary:
	var out: Dictionary = data.duplicate(true)
	out["state"]["field_gauges"] = {}
	return out
