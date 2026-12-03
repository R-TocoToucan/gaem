class_name CombatSession
extends DebuggableSession
## One combat: RNG, processor, content, and state. Saved as kind "combat", version 1.

const SAVE_KIND: String = "combat"
const SAVE_VERSION: int = 1

var state: CombatState = CombatState.new()
var rules: CombatRules
var registry: ContentRegistry
var rng: RngService
var proc: CommandProcessor = CommandProcessor.new()
var _seed: int = 0


func _init(run_seed: int, p_registry: ContentRegistry, p_rules: CombatRules) -> void:
	_seed = run_seed
	registry = p_registry
	rules = p_rules
	rng = RngService.new(run_seed)
	proc.register(CommandTypes.COMBAT_BEGIN, _begin)


## Builds the state from content and shuffles every draw pile once (slot order, shuffle stream).
func setup(party: Array[Dictionary], enemies: Array[StringName]) -> void:
	state = CombatSetup.create(registry, party, enemies, rules)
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


func _begin(_cmd: GameCommand, ctx: CommandContext) -> void:
	if state.began:
		ctx.reject(EventTypes.REASON_ALREADY_BEGUN)
		return
	state.began = true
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
