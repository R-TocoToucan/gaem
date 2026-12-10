class_name AttributeDef
extends ContentDef
## An attribute (element) with a gauge.

## The battlefield gauge this attribute fills (a GaugeDef with owner battlefield).
@export var gauge: StringName = &""


func type_prefix() -> StringName:
	return &"attribute"


func validate(registry: ContentRegistry) -> Array[String]:
	var problems: Array[String] = super.validate(registry)
	if not registry.has(gauge):
		problems.append("gauge '%s' does not exist" % gauge)
	else:
		var def: ContentDef = registry.get_def(gauge)
		if not def is GaugeDef or def.owner != GaugeDef.OWNER_BATTLEFIELD:
			problems.append("gauge '%s' is not a battlefield gauge" % gauge)
	return problems
