class_name QueuedEffect
extends RefCounted
## An effect waiting in the pipeline: what to do, who caused it, and whom it hits.

var spec: EffectSpec
var source: Dictionary
var targets: Array[Dictionary]


func _init(p_spec: EffectSpec, p_source: Dictionary, p_targets: Array[Dictionary]) -> void:
	spec = p_spec
	source = p_source
	targets = p_targets
