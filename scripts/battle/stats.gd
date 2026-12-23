## StatCalc — level scaling for creature stats (pure, no Node types).
class_name StatCalc
extends RefCounted


## Standard stat: floor(base * level / 50) + 5
static func stat_at_level(base: int, level: int) -> int:
	return (base * level) / 50 + 5


## HP: floor(base_hp * level / 50) + level + 10
static func hp_at_level(base_hp: int, level: int) -> int:
	return (base_hp * level) / 50 + level + 10
