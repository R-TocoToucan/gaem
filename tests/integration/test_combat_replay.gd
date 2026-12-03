extends GutTest
## A few rounds of turn.end commands replay to the same state hash.

const ROUNDS: int = 4


func test_replay_of_several_rounds_gives_the_same_hash() -> void:
	var reg: ContentRegistry = CombatFixture.registry()
	var s: CombatSession = CombatFixture.session(reg)
	CombatFixture.submit(s, CommandTypes.COMBAT_BEGIN)
	while s.state.round <= ROUNDS and s.state.phase == CombatState.PHASE_ACTIONS:
		_play_what_you_can(s)
		CombatFixture.end_current_turn(s)
	var out: Dictionary = ReplayFile.replay(
		ReplayFile.from_bytes(ReplayFile.to_bytes(s)),
		func(run_seed: int) -> DebuggableSession: return CombatFixture.session(reg, run_seed)
	)
	assert_true(out["ok"])
	assert_true(out["matches"])
	assert_gt(s.proc.command_log.size(), 3 * ROUNDS)
	assert_gt(_count_events(s, EventTypes.CARD_PLAYED), 0, "the replay includes card plays")


func test_save_load_mid_combat_continues_identically() -> void:
	var reg: ContentRegistry = CombatFixture.registry()
	var a: CombatSession = CombatFixture.session(reg)
	CombatFixture.submit(a, CommandTypes.COMBAT_BEGIN)
	for i: int in 4:
		CombatFixture.end_current_turn(a)
	var b: CombatSession = CombatSession.new(0, reg, a.rules)
	b.load_dict(SaveCodec.decode(SaveCodec.encode("combat", 1, a.to_dict())).data)
	assert_eq(b.state_hash(), a.state_hash())
	for i: int in 6:
		CombatFixture.end_current_turn(a)
		CombatFixture.end_current_turn(b)
	assert_eq(b.state_hash(), a.state_hash())


## The current ally plays the first card in its hand that it can afford, aimed at the first
## living enemy part or at itself.
func _play_what_you_can(s: CombatSession) -> void:
	var slot: int = s.state.current["slot"]
	var ally: AllyState = UnitRef.unit_state(s.state, s.state.current)
	for instance: int in ally.deck.hand.duplicate():
		var card: CardDef = s.registry.get_def(ally.deck.cards[instance])
		if card.cost > ally.energy:
			continue
		var target: Dictionary = {}
		if card.target_kind == EffectTargets.KIND_ENEMY:
			target = UnitRef.enemy_part(0, 0)
		elif card.target_kind == EffectTargets.KIND_ALLY:
			target = UnitRef.ally(slot)
		s.proc.submit(
			GameCommand.new(CommandTypes.CARD_PLAY, slot, {"instance": instance, "target": target})
		)
		s.proc.process_pending()
		if s.state.phase != CombatState.PHASE_ACTIONS:
			return


func _count_events(s: CombatSession, type: StringName) -> int:
	var n: int = 0
	for i: int in s.proc.event_log.size():
		if s.proc.event_log.at(i).type == type:
			n += 1
	return n
