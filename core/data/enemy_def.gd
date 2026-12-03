class_name EnemyDef
extends ContentDef
## An enemy made of one or more parts. Action patterns are added by enemy-ai.

@export var parts: Array[PartDef] = []


func type_prefix() -> StringName:
	return &"enemy"


func validate(registry: ContentRegistry) -> Array[String]:
	var problems: Array[String] = super.validate(registry)
	if parts.is_empty():
		problems.append("parts must not be empty")
	var seen: Dictionary[StringName, bool] = {}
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
		for part_problem: String in part.validate(registry):
			problems.append("part '%s': %s" % [part.id, part_problem])
	return problems
