## DamageCalc — the core damage formula (pure, no Node types).
class_name DamageCalc
extends RefCounted


## Calculate one hit of damage.
##
## Formula:
##   raw = floor((2 * level / 5 + 2) * power * (attacker_atk / defender_def) / 50) + 2
##   raw *= 1.2 if STAB, *= type_mult, *= 1.5 if crit, *= rng.randf_range(0.85, 1.0)
##   damage = floor(raw)
##
## type_mult == 0 means "not very effective to zero" (immunity): returns 0.
## power == 0 (status moves such as guard_up): returns 0 damage.
## crit is an optional 8th argument (default false); when true it multiplies the
## total by 1.5 AFTER STAB and type effectiveness and BEFORE the random variance.
## It is a pure input, not an internal rng draw, so paired same-seed calls stay
## deterministic (the caller rolls the crit chance itself and passes the result).
## Returns { "damage": int, "stab": bool, "effective": float, "crit": bool }.
static func calculate(
	level: int,
	power: int,
	attacker_atk: int,
	defender_def: int,
	stab: bool,
	type_mult: float,
	rng: RandomNumberGenerator,
	crit: bool = false
) -> Dictionary:
	if power <= 0 or type_mult <= 0.0:
		return { "damage": 0, "stab": stab, "effective": type_mult, "crit": crit }
	var def_value := maxi(defender_def, 1)
	var raw := float(((2 * level) / 5 + 2) * power * float(attacker_atk) / float(def_value) / 50.0) + 2.0
	if stab:
		raw *= 1.2
	raw *= type_mult
	if crit:
		raw *= 1.5
	raw *= rng.randf_range(0.85, 1.0)
	return { "damage": int(floor(raw)), "stab": stab, "effective": type_mult, "crit": crit }


## Roll a hit check. `accuracy` is a percentage (0..100).
## 100 always hits, 0 always misses; in between it hits with probability accuracy/100.
static func roll_hit(accuracy: int, rng: RandomNumberGenerator) -> bool:
	if accuracy >= 100:
		return true
	if accuracy <= 0:
		return false
	return (rng.randf() * 100.0) < float(accuracy)
