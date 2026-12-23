## DamageCalc — the core damage formula (pure, no Node types).
class_name DamageCalc
extends RefCounted


## Calculate one hit of damage.
##
## Formula:
##   raw = floor((2 * level / 5 + 2) * power * (attacker_atk / defender_def) / 50) + 2
##   raw *= 1.2 if STAB, *= type_mult, *= rng.randf_range(0.85, 1.0)
##   damage = floor(raw)
##
## type_mult == 0 means "not very effective to zero" (immunity): returns 0.
## power == 0 (status moves such as guard_up): returns 0 damage.
## Returns { "damage": int, "stab": bool, "effective": float }.
static func calculate(
	level: int,
	power: int,
	attacker_atk: int,
	defender_def: int,
	stab: bool,
	type_mult: float,
	rng: RandomNumberGenerator
) -> Dictionary:
	if power <= 0 or type_mult <= 0.0:
		return { "damage": 0, "stab": stab, "effective": type_mult }
	var def_value := maxi(defender_def, 1)
	var raw := float(((2 * level) / 5 + 2) * power * float(attacker_atk) / float(def_value) / 50.0) + 2.0
	if stab:
		raw *= 1.2
	raw *= type_mult
	raw *= rng.randf_range(0.85, 1.0)
	return { "damage": int(floor(raw)), "stab": stab, "effective": type_mult }
