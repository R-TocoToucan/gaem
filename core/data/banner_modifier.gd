class_name BannerModifier
extends Resource
## A passive change an installed banner gives its owner's whole party, stored as a sub-resource.

## Added to each hit the party deals, before percentages.
const OUTGOING_FLAT: StringName = &"outgoing_flat"
## Taken off each hit the party takes, after percentages and before shields.
const INCOMING_FLAT: StringName = &"incoming_flat"
const KINDS: Array[StringName] = [OUTGOING_FLAT, INCOMING_FLAT]

@export var kind: StringName = &""
@export var value: int = 0
