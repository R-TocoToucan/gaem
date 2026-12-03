extends GutTest
## A few rounds of turn.end commands replay to the same state hash.

const ROUNDS: int = 4


func test_replay_of_several_rounds_gives_the_same_hash() -> void:
	var reg: ContentRegistry = CombatFixture.registry()
	var s: CombatSession = CombatFixture.session(reg)
	CombatFixture.submit(s, CommandTypes.COMBAT_BEGIN)
	while s.state.round <= ROUNDS:
		CombatFixture.end_current_turn(s)
	var out: Dictionary = ReplayFile.replay(
		ReplayFile.from_bytes(ReplayFile.to_bytes(s)),
		func(run_seed: int) -> DebuggableSession: return CombatFixture.session(reg, run_seed)
	)
	assert_true(out["ok"])
	assert_true(out["matches"])
	assert_gt(s.proc.command_log.size(), 3 * ROUNDS)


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
