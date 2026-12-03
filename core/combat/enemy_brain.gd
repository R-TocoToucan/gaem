class_name EnemyBrain
extends RefCounted
## Hook for enemy behavior (M1a-4 fills these in). Does nothing yet.


## Called at round start, after speeds are rolled, to choose enemy intents.
static func plan_round(_session: CombatSession) -> void:
	pass


## Called when an enemy part's turn comes.
static func act(_session: CombatSession, _unit: Dictionary) -> void:
	pass
