extends "res://tests/game_test_base.gd"

# Step 8 of the plan: developer keys, gone from a release build.
#   godot --headless --path . -s res://tests/debug_test.gd

func run_tests() -> void:
	var tools = game.get_node("DebugTools")
	check(tools.enabled == OS.is_debug_build(), "the keys follow the kind of build")

	print("-- data")
	await press(KEY_F1)
	await frames(3)
	check(tools.panel != null and tools.panel.text.contains("Bag: Pawn 7"), "F1 shows the data")
	await press(KEY_F1)
	await frames(3)
	check(tools.panel == null, "F1 again hides it")

	print("-- points")
	await press(KEY_F3)
	await press(KEY_F3)
	check(tower.skill_points == 2, "F3 gives a point each time")

	print("-- rounds")
	await press(KEY_F2)
	await wait_for_player_turn()
	await secs(1.0)
	check(gm.round_number == 2 and em.enemies_in_play.size() == 4, "F2 jumps to the next round")
	await press(KEY_F2)
	await wait_for_player_turn()
	await secs(1.0)
	await press(KEY_F2)
	await wait_for_player_turn()
	await secs(1.0)
	check(gm.round_number == 4 and cm.player_hand.size() == 5, "and on to round 4")
	await press(KEY_SPACE)
	await press(KEY_F2)
	await wait_for_player_turn()
	check(gm.round_number == 4, "not while the enemies are taking their turn")

	print("-- a release build")
	tools.enabled = false
	var points: int = tower.skill_points
	for key in [KEY_F1, KEY_F2, KEY_F3, KEY_F4]:
		await press(key)
	await frames(5)
	check(tools.panel == null and tower.skill_points == points and gm.round_number == 4 and current_scene == game, "none of the keys does anything")
	var removed = load("res://scripts/debug.gd").new()
	removed.enabled = false
	game.add_child(removed)
	await frames(3)
	check(not is_instance_valid(removed), "and the node takes itself out")
