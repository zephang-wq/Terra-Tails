extends GutTest

## Validates EvolutionCalc (pure logic over species/creature dicts).


func test_evolve_at_threshold() -> void:
	var creature := {"species_id": "cinderpup", "level": 16}
	var species := {"evolve": {"level": 16, "to": "blazeclaw"}}
	assert_true(EvolutionCalc.should_evolve(creature, species), "level == evolve.level must evolve")


func test_evolve_above_threshold() -> void:
	var creature := {"species_id": "cinderpup", "level": 20}
	var species := {"evolve": {"level": 16, "to": "blazeclaw"}}
	assert_true(EvolutionCalc.should_evolve(creature, species), "level > evolve.level must evolve")


func test_no_evolve_below_threshold() -> void:
	var creature := {"species_id": "cinderpup", "level": 15}
	var species := {"evolve": {"level": 16, "to": "blazeclaw"}}
	assert_false(EvolutionCalc.should_evolve(creature, species), "level < evolve.level must not evolve")


func test_final_form_never_evolves() -> void:
	var creature := {"species_id": "blazeclaw", "level": 99}
	var species := {"evolve": null}
	assert_false(EvolutionCalc.should_evolve(creature, species), "final form (evolve null) never evolves")


func test_evolve_without_target_never_evolves() -> void:
	var creature := {"species_id": "x", "level": 30}
	var species := {"evolve": {"level": 16}}
	assert_false(EvolutionCalc.should_evolve(creature, species), "evolve without 'to' must not evolve")


func test_target_of_returns_species_id() -> void:
	var species := {"evolve": {"level": 16, "to": "brineshield"}}
	assert_eq(EvolutionCalc.target_of(species), "brineshield", "target_of returns the evolve.to id")


func test_target_of_final_form_is_empty() -> void:
	assert_eq(EvolutionCalc.target_of({"evolve": null}), "", "null evolve -> empty target")
	assert_eq(EvolutionCalc.target_of({}), "", "missing evolve -> empty target")
