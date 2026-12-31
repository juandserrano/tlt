extends "res://tests/game_test_base.gd"

# Step 9 of the plan: from round 4 some pawns arrive as elites.
#   godot --headless --path . -s res://tests/elite_test.gd

const STANDARD = 0
const VOLATILE = 1
const ENRAGED = 2
const ARMORED = 3

func elite(variant: int, q: int, r: int):
	var enemy = await place_enemy(PAWN, q, r)
	enemy.set_variant(variant)
	return enemy

func turn() -> void:
	await end_turn()
	await secs(1.0)

func shoot(card, enemy) -> void:
	await click_card(card)
	await click_enemy(enemy)

func run_tests() -> void:
	print("-- how often")
	seed(1)
	for case in [[1, 0.0], [3, 0.0], [4, 0.2], [5, 0.25], [8, 0.4], [40, 1.0]]:
		check(is_equal_approx(em.elite_chance(case[0]), case[1]), "round %d: %d%% elites" % [case[0], case[1] * 100])
	em.round_number = 4
	var rolled := [0, 0, 0, 0]
	for i in 30000:
		rolled[em.roll_variant(PAWN)] += 1
	check(absf(rolled[STANDARD] / 30000.0 - 0.8) < 0.01, "about 1 pawn in 5 rolls elite on round 4")
	check([VOLATILE, ENRAGED, ARMORED].all(func(v): return absf(rolled[v] / 30000.0 - 0.2 / 3.0) < 0.008), "the three kinds are equally likely")
	check(range(100).all(func(_i): return em.roll_variant(KNIGHT) == STANDARD and em.roll_variant(KING) == STANDARD), "only pawns")
	em.round_number = 1

	print("-- enraged")
	await clear_board()
	var enraged = await elite(ENRAGED, 8, 0)
	await turn()
	check(em.hex_distance(enraged.current_tile, Vector2i.ZERO) == 6, "walks 2 tiles")

	print("-- armored")
	await clear_board()
	var armored = await elite(ARMORED, 4, 0)
	var first = await give_card(C_PAWN)
	await shoot(first, armored)
	check(not armored.is_doomed(), "one arrow in the air does not doom it")
	await secs(1.0)
	check(not dead(armored) and armored.armor == 0, "the first hit is blocked")
	var second = await give_card(C_PAWN)
	await shoot(second, armored)
	check(armored.is_doomed(), "the next arrow dooms it")
	await secs(1.0)
	check(dead(armored), "and kills it")

	print("-- volatile reaching the tower")
	await clear_board()
	tower.current_health = tower.max_health
	var bomb = await elite(VOLATILE, 2, 0)
	var friend = await place_enemy(KING, 3, 0)
	friend.moves_per_turn = 0
	friend.attack_damage = 0
	await turn()
	check(tower.current_health == 15, "exactly 5 damage to the tower (%d left)" % tower.current_health)
	check(dead(bomb), "it is gone")
	check(friend.current_health == 2, "its neighbor takes 2")

	print("-- volatile shot down")
	await clear_board()
	tower.current_health = tower.max_health
	bomb = await elite(VOLATILE, 2, 0)
	var card = await give_card(C_PAWN)
	await shoot(card, bomb)
	await secs(1.0)
	check(dead(bomb) and tower.current_health == 18, "next to the tower, the blast costs 2")
	await clear_board()
	tower.current_health = tower.max_health
	bomb = await elite(VOLATILE, 6, 0)
	var near = await place_enemy(KNIGHT, 7, 0)
	var far = await place_enemy(KNIGHT, 8, 0)
	bomb.take_damage(1)
	await secs(0.5)
	check(tower.current_health == 20, "away from the tower it costs nothing")
	check(dead(near) and not dead(far) and far.current_health == 2, "only the tiles around it are caught")

	print("-- chain")
	await clear_board()
	tower.current_health = tower.max_health
	var chain := []
	for q in [2, 3, 4]:
		chain.append(await elite(VOLATILE, q, 0))
	chain[2].take_damage(1)
	await secs(0.5)
	check(chain.all(func(e): return dead(e)) and em.enemies_in_play.is_empty(), "one sets off the next")
	check(tower.current_health == 18, "only the one beside the tower hurts it")

	print("-- in the waves")
	await clear_board()
	em.round_number = 40 # every pawn is an elite
	em.bag.assign([PAWN, PAWN, PAWN])
	await turn()
	check(em.enemies_in_play.size() == 3 and em.enemies_in_play.all(func(e): return e.variant != STANDARD and e.variant_ring != null), "arriving elites wear their ring")
