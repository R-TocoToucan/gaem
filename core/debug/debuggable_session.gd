class_name DebuggableSession
extends RefCounted
## What a game session exposes to the debug tools (replay files, console, event viewer).


func run_seed() -> int:
	assert(false, "DebuggableSession.run_seed must be overridden")
	return 0


func processor() -> CommandProcessor:
	assert(false, "DebuggableSession.processor must be overridden")
	return null


## StateHash of the session's whole state.
func state_hash() -> String:
	assert(false, "DebuggableSession.state_hash must be overridden")
	return ""
