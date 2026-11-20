## User preferences for combat presentation (tempo / skip). Visual only.
class_name CombatPresentationSettings
extends RefCounted

static var disabled := false
static var speed_2x := false

static func time_mul() -> float:
	return 0.5 if speed_2x else 1.0