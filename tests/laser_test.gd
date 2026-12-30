extends "res://tests/game_test_base.gd"

# Step 7 of the plan: the queen warns, then fires a laser one turn later.
#   godot --headless --path . -s res://tests/laser_test.gd

func turn() -> void:
	await end_turn()
	await secs(1.0)

func run_tests() -> void:
	print("-- charge and fire")
	await clear_board()
	var queen = await place_enemy(QUEEN, 9, 0)
	em.laser_chance = 1.0
	await turn()
	check(queen.is_charging and queen.current_tile == Vector2i(9, 0), "she stops to charge")
	check(tower.current_health == 20, "no damage yet")
	check(is_instance_valid(queen.charge_beam), "a warning line stays on screen")
	var middle: Vector3 = (queen.position + Vector3.ZERO) / 2.0 + Vector3(0, 1.2, 0)
	check(queen.charge_beam.global_position.distance_to(middle) < 0.1, "and it joins her to the tower")
	em.laser_chance = 0.0
	await turn()
	check(tower.current_health == 17, "3 damage on the next turn, from 9 tiles away")
	check(not queen.is_charging and queen.current_tile == Vector2i(9, 0), "firing uses her turn")
	await turn()
	check(queen.current_tile != Vector2i(9, 0) and tower.current_health == 17, "then she walks on")

	print("-- killed while charging")
	await clear_board()
	tower.current_health = tower.max_health
	queen = await place_enemy(QUEEN, 7, 0)
	em.laser_chance = 1.0
	await turn()
	check(queen.is_charging, "set-up: she is charging")
	queen.take_damage(queen.current_health)
	await turn()
	check(tower.current_health == 20, "a dead queen does not fire")

	print("-- only queens")
	await clear_board()
	var others := []
	for kind in [PAWN, KNIGHT, BISHOP, KING]:
		others.append(await place_enemy(kind, 8, -others.size() * 2))
	await turn()
	check(others.all(func(e): return not e.is_charging), "no other piece charges")
