class_name CommandTypes
extends RefCounted
## Command type names, format "area.action". Real game commands are added from M1a.
## (debug.echo / debug.fail live in the test code only.)

const COMBAT_BEGIN: StringName = &"combat.begin"
const TURN_END: StringName = &"turn.end"
const CARD_PLAY: StringName = &"card.play"
const BANNER_ACTIVATE: StringName = &"banner.activate"
