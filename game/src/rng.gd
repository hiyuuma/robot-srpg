## Deterministic PCG32 RNG. Seed-injectable for reproducible battles/AI.
class_name Srng
extends RefCounted

var _state: int = 0
var _inc: int = 0

func _init(seed: int = 1, seq: int = 1) -> void:
	seed_rng(seed, seq)

func seed_rng(seed: int, seq: int = 1) -> void:
	_state = 0
	_inc = ((seq << 1) | 1) 
	next_u32()
	_state = (_state + seed) 
	next_u32()

func next_u32() -> int:
	var old := _state
	_state = (old * 6364136223846793005 + _inc) 
	var xorshifted := int((((old >> 18) ^ old) >> 27) & 0xFFFFFFFF)
	var rot := int(old >> 59)
	return ((xorshifted >> rot) | (xorshifted << ((-rot) & 31))) & 0xFFFFFFFF

## float in [0,1)
func next_f() -> float:
	return next_u32() / 4294967296.0

## int in [a, b] inclusive
func randi_range(a: int, b: int) -> int:
	if b <= a:
		return a
	return a + int(next_u32() % int(b - a + 1))

## true with probability pct (percent)
func chance(pct: float) -> bool:
	return next_f() * 100.0 < pct

## float in [lo, hi)
func next_f_range(lo: float, hi: float) -> float:
	return lo + next_f() * (hi - lo)
