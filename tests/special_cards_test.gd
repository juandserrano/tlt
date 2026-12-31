extends "res://tests/game_test_base.gd"

# Step 2 of the plan: cannonball, landmines and halo reach every enemy they should.
#   godot --headless --path . -s res://tests/special_cards_test.gd

func ground_pos(q: int, r: int) -> Vector2:
	return cam.unproject_position(grid.axial_to_world(q, r))

func fire_cannon_at(q: int, r: int) -> void:
	var ball = await give_card(C_CANNON)
	await click_card(ball)
	await frames(15)
	await click(ground_pos(q, r))
	await secs(3.0)
	check(not in_hand(ball), "the cannonball card is used")

func play_button(card) -> void:
	await click_card(card)
	await click(card.get_node("SpecialAttackButton").get_global_rect().get_center())

func distance(a: Vector2i, b: Vector2i) -> int:
	return em.hex_distance(a, b)

func run_tests() -> void:
	print("-- cannonball area")
	await clear_board()
	var centre := Vector2i(6, 0)
	var inside := []
	for tile in [Vector2i(6, 0), Vector2i(7, 0), Vector2i(5, 0), Vector2i(6, 1), Vector2i(6, -1), Vector2i(8, 0), Vector2i(4, 2), Vector2i(8, -2)]:
		inside.append(await place_enemy(PAWN, tile.x, tile.y))
	var outside = await place_enemy(PAWN, 9, 0)
	check(grid.tiles_in_radius(centre, 2).size() == 19, "the area is 19 tiles")
	var hp: int = tower.current_health
	var aim = await give_card(C_CANNON)
	await click_card(aim)
	var motion := InputEventMouseMotion.new()
	motion.position = ground_pos(centre.x, centre.y)
	root.push_input(motion, true)
	await frames(10)
	check(grid.highlighted_indices.size() == 19, "aiming shows the 19 tiles of the area")
	cm.cancel_targeting()
	await frames(5)
	check(grid.highlighted_indices.size() == 0, "cancelling hides the area")
	cm.destroy_card_after_use(aim)
	await frames(5)
	await fire_cannon_at(centre.x, centre.y)
	check(inside.all(func(e): return dead(e)), "every enemy in the area is hit")
	check(not dead(outside), "an enemy 3 tiles away is not")
	check(tower.current_health == hp, "the tower is safe far from the blast")

	print("-- cannonball next to the tower")
	await clear_board()
	hp = tower.current_health
	await fire_cannon_at(2, 0)
	check(tower.current_health == hp - 1, "the tower takes 1 damage when the area covers it")
	await fire_cannon_at(3, 0)
	check(tower.current_health == hp - 1, "no damage when the tower is just outside the area")

	print("-- landmines")
	await clear_board()
	var on_dirt := []
	var on_grass = null
	for tile in grid.get_all_dirt_tiles():
		if on_dirt.size() < 6 and distance(tile, Vector2i.ZERO) >= 3:
			on_dirt.append(await place_enemy(PAWN, tile.x, tile.y))
	for tile in grid.tile_indices.keys():
		if on_grass == null and not grid.is_dirt(tile) and distance(tile, Vector2i.ZERO) == 5:
			on_grass = await place_enemy(PAWN, tile.x, tile.y)
	var mines = await give_card(C_MINES)
	await play_button(mines)
	await secs(2.0)
	check(on_dirt.size() == 6 and on_dirt.all(func(e): return dead(e)), "every enemy on dirt is hit")
	check(on_grass != null and not dead(on_grass), "an enemy on grass is not")
	check(not in_hand(mines), "the landmines card is used")

	print("-- halo")
	await clear_board()
	var knights := []
	for tile in [Vector2i(2, 0), Vector2i(-5, 0), Vector2i(0, 9), Vector2i(10, -10), Vector2i(-6, -4)]:
		knights.append(await place_enemy(KNIGHT, tile.x, tile.y))
	var pawn = await place_enemy(PAWN, 0, -4)
	grid_halo()
	await press(KEY_SPACE)
	check(gm.state == PLAYER_TURN or not get_nodes_in_group("projectiles").is_empty(), "set-up: the wave is travelling")
	await secs(4.0)
	await wait_for_player_turn()
	check(knights.all(func(e): return is_instance_valid(e) and e.current_health == 1), "the halo does exactly 1 damage to each enemy")
	check(dead(pawn), "and kills pawns")

func grid_halo() -> void:
	load("res://resources/cards/halo.tres").halo()
