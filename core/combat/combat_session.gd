class_name CombatSession
extends DebuggableSession
## One combat: RNG, processor, content, and state. Saved as kind "combat", version 6.

const SAVE_KIND: String = "combat"
const SAVE_VERSION: int = 6

var state: CombatState = CombatState.new()
var rules: CombatRules
var registry: ContentRegistry
var rng: RngService
var proc: CommandProcessor = CommandProcessor.new()
var pipeline: TriggerPipeline = TriggerPipeline.new()
## Trigger ID of each status instance that has one (see Statuses); rebuilt on load, never saved.
var status_triggers: Dictionary[String, int] = {}
## Trigger IDs of the gauge triggers (see Gauges); rebuilt on load, never saved.
var gauge_triggers: Array[int] = []
## What the current card's gauge_consume removed, for `scale_by: consumed`. A command runs to the
## end before the next one starts, so it never needs saving.
var consumed: int = 0
## The card being resolved (chosen target, chain hits, tier crossing).
var play: CardPlayState = CardPlayState.new()
## Trigger IDs of each persistent card or installed banner (see CardTriggers); rebuilt on load.
var card_triggers: Dictionary[int, Array] = {}
var _seed: int = 0


func _init(run_seed: int, p_registry: ContentRegistry, p_rules: CombatRules) -> void:
	_seed = run_seed
	registry = p_registry
	rules = p_rules
	rng = RngService.new(run_seed)
	proc.register(CommandTypes.COMBAT_BEGIN, _begin)
	proc.register(CommandTypes.TURN_END, _turn_end)
	proc.register(CommandTypes.CARD_PLAY, _card_play)
	proc.register(CommandTypes.BANNER_ACTIVATE, _banner_activate)
	pipeline.register(BreakTrigger.new())


## Builds the state from content and shuffles every draw pile once (slot order, shuffle stream).
func setup(party: Array[Dictionary], enemies: Array[StringName]) -> void:
	state = CombatSetup.create(registry, party, enemies, rules)
	_rebuild_triggers()
	for ally: AllyState in state.allies:
		rng.stream(RngStreams.SHUFFLE).shuffle(ally.deck.draw_pile)


func run_seed() -> int:
	return _seed


func processor() -> CommandProcessor:
	return proc


func state_hash() -> String:
	return StateHash.of({"state": state.to_dict(), "rng": rng.save_state()})


func to_dict() -> Dictionary:
	return {"state": state.to_dict(), "rng": rng.save_state()}


func load_dict(d: Dictionary) -> void:
	state.load_dict(d["state"])
	_seed = d["rng"]["seed"]
	rng.load_state(d["rng"])
	_rebuild_triggers()


func _rebuild_triggers() -> void:
	Statuses.rebuild_triggers(self)
	Gauges.rebuild_triggers(self)
	CardTriggers.rebuild(self)


func _begin(_cmd: GameCommand, ctx: CommandContext) -> void:
	if state.phase != CombatState.PHASE_SETUP:
		ctx.reject(EventTypes.REASON_ALREADY_BEGUN)
		return
	state.phase = CombatState.PHASE_ACTIONS
	var allies: Array[Dictionary] = []
	for a: AllyState in state.allies:
		allies.append({"slot": a.slot, "character": String(a.character), "hp": a.hp})
	var enemies: Array[Dictionary] = []
	for e: EnemyState in state.enemies:
		enemies.append({"index": e.index, "enemy": String(e.enemy)})
	ctx.emit_event(EventTypes.COMBAT_STARTED, {"allies": allies, "enemies": enemies})
	var stream: RngStream = rng.stream(RngStreams.SHUFFLE)
	for a: AllyState in state.allies:
		DeckCycle.draw(a.deck, rules.start_hand, rules.hand_limit, stream, ctx, a.slot)
	TurnOrder.start_round(self, ctx)
	TurnOrder.advance(self, ctx)


## Ends the current ally's action (cmd.slot must be that ally).
func _turn_end(cmd: GameCommand, ctx: CommandContext) -> void:
	if state.phase == CombatState.PHASE_WON or state.phase == CombatState.PHASE_LOST:
		ctx.reject(EventTypes.REASON_COMBAT_OVER)
		return
	var unit: Dictionary = state.current
	if unit.is_empty() or not UnitRef.is_ally(unit) or unit["slot"] != cmd.slot:
		ctx.reject(EventTypes.REASON_NOT_YOUR_TURN)
		return
	TurnOrder.finish_turn(state, ctx)
	TurnOrder.advance(self, ctx)


func _card_play(cmd: GameCommand, ctx: CommandContext) -> void:
	var reason: StringName = CardPlay.check(self, cmd)
	if reason != &"":
		ctx.reject(reason)
		return
	CardPlay.execute(self, cmd, ctx)


func _banner_activate(cmd: GameCommand, ctx: CommandContext) -> void:
	var reason: StringName = Banners.check_activate(self, cmd)
	if reason != &"":
		ctx.reject(reason)
		return
	Banners.activate(self, cmd, ctx)
