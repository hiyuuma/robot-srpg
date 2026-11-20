## Morale (気力) rules, DESIGN §5: init 100, range 50..150.
## Events: hit landed +2 / damaged +2 / evaded +1 / kill +5 / ally destroyed -5.
class_name Morale
extends RefCounted

const EV_HIT := 2        # attacker lands a hit
const EV_DAMAGED := 2    # defender takes damage
const EV_EVADE := 1      # defender evades
const EV_KILL := 5       # attacker destroys target
const EV_ALLY_DOWN := -5 # every other unit on the victim's side

static func on_hit(att: CombatUnit) -> void: att.add_morale(EV_HIT)
static func on_damaged(def: CombatUnit) -> void: def.add_morale(EV_DAMAGED)
static func on_evade(def: CombatUnit) -> void: def.add_morale(EV_EVADE)
static func on_kill(att: CombatUnit) -> void:
	att.add_morale(EV_KILL)
	att.kills += 1
static func on_unit_destroyed(battle: Battle, dead: CombatUnit) -> void:
	for u in battle.alive_units(dead.side):
		u.add_morale(EV_ALLY_DOWN)
