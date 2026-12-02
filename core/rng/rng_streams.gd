class_name RngStreams
extends RefCounted
## Fixed stream IDs (ADR-001, spec/m0-rng.md 2.2).
## Never change or reuse an ID; add new purposes with the next number.

const MAP: int = 1
const COMBAT: int = 2
const REWARD: int = 3
const EVENT: int = 4
const SHUFFLE: int = 5
