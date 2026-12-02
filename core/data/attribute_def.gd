class_name AttributeDef
extends ContentDef
## An attribute (element) with a gauge. The trigger effect is added by attribute-gauge.

@export var gauge_max: int = 0


func type_prefix() -> StringName:
	return &"attribute"


func validate(registry: ContentRegistry) -> Array[String]:
	var problems: Array[String] = super.validate(registry)
	if gauge_max <= 0:
		problems.append("gauge_max must be > 0 (is %d)" % gauge_max)
	return problems
