extends "res://tests/game_test_base.gd"

# Step 5 of the plan: rounds with finite enemy bags, won by clearing them.
#   godot --headless --path . -s res://tests/round_test.gd

const ROUND_WON = 7

func counts(list: Array) -> Array:
	var found := [0, 0, 0, 0, 0] # pawn, knight, bishop, queen, king
	for kind in list:
		found[kind] += 1
	return found

func on_board() -> Array:
	return counts(em.enemies_in_play.map(func(e): return int(e.enemy_class)))

func shared_tiles() -> bool:
	var seen := {}
	for enemy in em.enemies_in_play:
		if seen.has(enemy.current_tile): return true
		seen[enemy.current_tile] = true
	return false

func kill_everything() -> void:
	for enemy in em.enemies_in_play.duplicate():
		enemy.take_damage(100)

func run_tests() -> void:
	print("-- bags and opening waves")
	var bags := [[10, 0, 2, 0, 0], [10, 3, 3, 0, 0], [15, 6, 6, 1, 0], [15, 10, 8, 1, 1], [15, 10, 8, 1, 1]]
	var openings := [[3, 0, 0, 0, 0], [3, 1, 0, 0, 0], [3, 1, 1, 0, 0], [3, 2, 1, 0, 0], [3, 2, 1, 0, 0]]
	var script = load("res://scripts/level_resource.gd")
	for i in 5:
		var level = script.for_round(i + 1)
		check(counts(level.bag()) == bags[i] and counts(level.opening_wave()) == openings[i], "round %d bag and opening wave" % (i + 1))

	print("-- round 1")
	check(on_board() == openings[0], "3 pawns open round 1")
	check(em.bag.size() == 9, "and leave the bag with 9")
	check(em.enemies_in_play.all(func(e): return em.hex_distance(e.current_tile, Vector2i.ZERO) == 12), "they arrive 12 tiles out")
	var hidden := 0
	var hand := Rect2(453, 818, 1016, 218)
	for q in range(-12, 13):
		for r in range(-12, 13):
			if em.hex_distance(Vector2i(q, r), Vector2i.ZERO) == 12:
				var at: Vector2 = cam.unproject_position(grid.axial_to_world(q, r) + Vector3(0, 0.5, 0))
				if hand.has_point(at) or not Rect2(0, 0, 1920, 1080).has_point(at): hidden += 1
	check(hidden == 0, "no arrival tile is off screen or behind the hand")

	var sizes := []
	var stacked := false
	while not em.bag.is_empty():
		var before: int = em.enemies_in_play.size()
		tower.current_health = tower.max_health
		await end_turn()
		sizes.append(em.enemies_in_play.size() - before)
		stacked = stacked or shared_tiles()
	check(sizes == [3, 3, 3], "3 arrive each turn until the bag is empty %s" % [sizes])
	check(not stacked, "never two on one tile")
	check(gm.state == PLAYER_TURN, "enemies left on the board: the round goes on")
	check(hud.round_label.text == "Round 1 - Enemies to come: 0", "the round and the bag are on screen")

	print("-- victory")
	grid.set_tile_as_moat(Vector2i(2, 0), true)
	tower.damage_player(5)
	var old_seed: int = grid.noise.seed
	kill_everything()
	await secs(1.0)
	check(gm.state == ROUND_WON and hud.round_complete_screen.visible, "clearing the board and the bag wins")
	# Step 11: the skill tree opens by itself when there are points to spend
	var screen = game.get_node("SkillScreen")
	check(screen.is_open() == (tower.skill_points > 0) and tower.skill_points > 0, "the skill tree opens over it")
	await press(KEY_K)
	var card = cm.player_hand[0]
	await click_card(card)
	check(cm.currently_selected_card == null, "cards rest on the victory screen")

	print("-- round 2")
	await press(KEY_SPACE)
	await wait_for_player_turn()
	await secs(1.0)
	check(gm.round_number == 2 and not hud.round_complete_screen.visible, "Space starts round 2")
	check(on_board() == openings[1] and em.bag.size() == 16 - 4, "with its opening wave and bag")
	check(tower.current_health == tower.max_health, "the tower is repaired")
	check(grid.noise.seed != old_seed and grid.moat_tiles.is_empty(), "new map, no moats")
	var grass = game.get_node("World/GrassPatch")
	check(grass.multimesh.instance_count == grid.tiles.size() * grass.grass_count_per_hex, "grass follows the new map")
	var deck: Array = cm.draw_pile + cm.discard_pile + cm.player_hand.map(func(c): return int(c.card_type))
	var expected: Array = load("res://resources/decks/round_2.tres").card_types()
	deck.sort()
	expected.sort()
	check(deck == expected and cm.player_hand.size() == 5, "round 2 deck, full hand")
	check(cm.actions_used == 0 and cm.discards_used == 0, "fresh turn")

	print("-- a second win")
	em.bag.clear()
	kill_everything()
	await secs(1.0)
	check(gm.state == ROUND_WON, "round 2 is won too")
	await press(KEY_K) # close the tree if it opened
	await press(KEY_SPACE)
	await wait_for_player_turn()
	await secs(1.0)
	check(gm.round_number == 3 and on_board() == openings[2], "round 3 starts")
