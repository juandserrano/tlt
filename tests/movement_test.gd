extends "res://tests/game_test_base.gd"

# Step 6 of the plan: each piece has its own speed and strength, and the moat holds two turns.
#   godot --headless --path . -s res://tests/movement_test.gd

const NAMES = ["pawn", "knight", "bishop", "queen", "king"]

func distance(enemy) -> int:
	return em.hex_distance(enemy.current_tile, Vector2i.ZERO)

func turn() -> void:
	tower.current_health = tower.max_health
	await end_turn()
	await secs(1.0)

func run_tests() -> void:
	var tiles := [1, 2, 3, 1, 2]
	var damage := [1, 1, 2, 1, 3]

	print("-- speed")
	for kind in 5:
		await clear_board()
		var enemy = await place_enemy(kind, 9, 0)
		await turn()
		check(9 - distance(enemy) == tiles[kind], "a %s covers %d tiles" % [NAMES[kind], tiles[kind]])

	print("-- damage, and no attack on arrival")
	for kind in 5:
		await clear_board()
		var enemy = await place_enemy(kind, 3, 0)
		await turn()
		check(distance(enemy) == 2 and tower.current_health == 20, "a %s stops next to the tower without attacking" % NAMES[kind])
		await end_turn()
		await secs(0.5)
		check(tower.current_health == 20 - damage[kind], "and hits for %d on the next turn" % damage[kind])

	print("-- the moat holds two turns")
	await clear_board()
	var pawn = await place_enemy(PAWN, 3, 0)
	# Wall the pawn in so the moat is its only way forward
	for tile in [Vector2i(2, 0), Vector2i(2, 1)]:
		grid.set_tile_as_moat(tile, true)
	for tile in [Vector2i(3, -1), Vector2i(4, -1), Vector2i(4, 0), Vector2i(3, 1), Vector2i(2, 2)]:
		await place_enemy(PAWN, tile.x, tile.y)
	var walls: Array = em.enemies_in_play.slice(1)
	var order: Array = [pawn] + walls
	em.enemies_in_play.assign(order)
	for wall in walls:
		wall.moves_per_turn = 0
		wall.attack_damage = 0
	await turn()
	check(pawn.current_tile == Vector2i(3, 0) and grid.moat_tiles.size() == 2, "first turn: it stays and the moat too")
	await turn()
	check(pawn.current_tile == Vector2i(3, 0) and grid.moat_tiles.size() == 1, "second turn: it stays while the tile fills")
	await turn()
	check(distance(pawn) == 2, "third turn: it gets through")

	print("-- a fast piece stops at the moat")
	await clear_board()
	var bishop = await place_enemy(BISHOP, 5, 0)
	for q in range(-3, 4):
		for r in range(-3, 4):
			if em.hex_distance(Vector2i(q, r), Vector2i.ZERO) == 2:
				grid.set_tile_as_moat(Vector2i(q, r), true)
	await turn()
	check(distance(bishop) == 3 and bishop.shoring_turns == 1, "it moves up to the edge and starts filling")

	print("-- a dodge never touches the moat")
	await clear_board()
	var knight = await place_enemy(KNIGHT, 3, 0)
	grid.set_tile_as_moat(Vector2i(2, 0), true)
	grid.set_tile_as_moat(Vector2i(2, 1), true)
	em.knight_evade(knight)
	check(grid.moat_tiles.size() == 2 and not grid.is_moat(knight.current_tile), "the knight goes around")
	check(distance(knight) >= 2 and knight.current_tile != Vector2i(3, 0), "and does move")
