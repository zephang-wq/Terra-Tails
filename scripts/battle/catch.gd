## CatchCalc — capture probability math (pure, no Node types).
class_name CatchCalc
extends RefCounted


## Ball tier multipliers (higher tier = better chance).
const BALLS := {
	"basic": 1.0,
	"good": 1.3,
	"great": 1.6,
	"elite": 2.0,
	"mythic": 2.5,
}


## Capture chance in [0.02, 0.95].
##
## chance = clamp((1 - hp_fraction) * base_catch * ball_bonus, 0.02, 0.95)
## - hp_fraction: 0.0 (full HP) .. 1.0 (fainted) — lower HP = easier catch.
## - base_catch: species catch_rate (0.05..0.8)
## - ball_bonus: one of BALLS values.
static func chance(hp_fraction: float, base_catch: float, ball_bonus: float) -> float:
	var raw := (1.0 - clampf(hp_fraction, 0.0, 1.0)) * base_catch * ball_bonus
	return clampf(raw, 0.02, 0.95)
