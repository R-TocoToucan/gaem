class_name EnemyDef
extends ContentDef
## An enemy made of one or more parts that share one HP pool (part-system).

@export var max_hp: int = 0
@export var parts: Array[PartDef] = []


func type_prefix() -> StringName:
	return &"enemy"


func validate(registry: ContentRegistry) -> Array[String]:
	var problems: Array[String] = super.validate(registry)
	if max_hp <= 0:
		problems.append("max_hp must be > 0 (is %d)" % max_hp)
	if parts.is_empty():
		problems.append("parts must not be empty")
	var seen: Dictionary[StringName, bool] = {}
	var stagger_total: int = 0
	for part: PartDef in parts:
		if part == null:
			problems.append("parts contains an empty entry")
			continue
		var id_issue: String = ContentDef.id_problem(part.id, part.type_prefix())
		if not id_issue.is_empty():
			problems.append("part: " + id_issue)
		if seen.has(part.id):
			problems.append("part id '%s' appears more than once" % part.id)
		seen[part.id] = true
		stagger_total += part.max_stagger
		for part_problem: String in part.validate(registry):
			problems.append("part '%s': %s" % [part.id, part_problem])
	if stagger_total <= max_hp:
		var message: String = (
			"total max_stagger (%d) should exceed max_hp (%d)" % [stagger_total, max_hp]
		)
		if parts.size() > 1:
			problems.append(message)
		else:
			push_warning("%s: %s" % [id, message])
	return problems
