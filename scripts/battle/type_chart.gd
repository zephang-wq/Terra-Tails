## TypeEffectiveness — chart lookups (pure, no Node types).
class_name TypeEffectiveness
extends RefCounted


## Multiply the per-defender chart lookups for a move of `attacker_type`
## against the defender's full type list.
##
## `chart` shape: { attacker_type: { defender_type: float } }.
## Unknown attacker or defender types count as neutral (×1).
static func multiplier(attacker_type: String, defender_types: Array, chart: Dictionary) -> float:
	var row: Variant = chart.get(attacker_type, {})
	if typeof(row) != TYPE_DICTIONARY:
		return 1.0
	var mult := 1.0
	for dt in defender_types:
		var entry: Variant = (row as Dictionary).get(dt, 1.0)
		mult *= float(entry)
	return mult
