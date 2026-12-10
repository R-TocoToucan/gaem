class_name GaugeGain
extends Resource
## One way a gauge rises, stored as a sub-resource inside the gauge (gauge, section 2.1).

const CARD_PLAYED: StringName = &"card_played"
const DAMAGE_BLOCKED: StringName = &"damage_blocked"
const DAMAGE_TAKEN_HP: StringName = &"damage_taken_hp"
const DAMAGE_TAKEN_TOTAL: StringName = &"damage_taken_total"
const EVENTS: Array[StringName] = [CARD_PLAYED, DAMAGE_BLOCKED, DAMAGE_TAKEN_HP, DAMAGE_TAKEN_TOTAL]

@export var event: StringName = &""
## Gained per `per` points of damage (damage events only).
@export var amount: int = 1
@export var per: int = 1
## card_played only: gain by card cost; costs past the end use the last entry.
@export var table: Array[int] = []
## card_played on a battlefield gauge: only cards of this attribute count.
@export var attribute: StringName = &""
## damage_taken_total only: percent counted for damage the owner dealt to itself.
@export var recoil_percent: int = 100


func validate() -> Array[String]:
	var problems: Array[String] = []
	if not EVENTS.has(event):
		problems.append("gain event '%s' is unknown" % event)
	if amount < 0:
		problems.append("gain amount must be >= 0 (is %d)" % amount)
	if per < 1:
		problems.append("gain per must be >= 1 (is %d)" % per)
	if recoil_percent < 0:
		problems.append("gain recoil_percent must be >= 0 (is %d)" % recoil_percent)
	if event == CARD_PLAYED and table.is_empty():
		problems.append("a card_played gain needs a table")
	for value: int in table:
		if value < 0:
			problems.append("gain table entries must be >= 0 (is %d)" % value)
	return problems
