extends "res://tests/game_test_base.gd"

# Step 11 of the plan: the skill tree and the upgrades that are numbers.
#   godot --headless --path . -s res://tests/skill_test.gd

const ROUND_WON = 7

var screen

# Learns skills and whatever they need, with level and points to spare
func learn(ids: Array) -> void:
	tower.level = 25
	tower.skill_points = 99
	for id in ids:
		check(tower.unlock(id), "learns " + id)

func forget_all() -> void:
	tower.skills.clear()
	tower.refresh_skill_stats()
	tower.current_health = tower.max_health
	cm._resize_grid()

func shoot(card_type: int, enemy) -> void:
	var card = await give_card(card_type)
	await click_card(card)
	await click_enemy(enemy)
	await secs(1.5)

func run_tests() -> void:
	screen = game.get_node("SkillScreen")
	var skills = load("res://scripts/skills.gd")

	print("-- the tree")
	var sound := true
	for id in skills.ALL:
		for other in skills.ALL[id].requires:
			sound = sound and skills.ALL.has(other)
	check(skills.ALL.size() == 29 and sound, "29 skills, every requirement exists (%d)" % skills.ALL.size())

	print("-- requirements, cost and refund")
	check(tower.unlock_block_reason("vitality_1") == "Not enough skill points", "no points, no skill")
	tower.skill_points = 3
	check(tower.unlock_block_reason("might_1") == "Reach level 2 first", "nor below its level")
	check(tower.unlock_block_reason("vitality_2") == "Requires Iron Skin I", "nor without what it hangs from")
	check(tower.unlock("vitality_1") and tower.skill_points == 2, "it costs its points")
	check(tower.max_health == 22 and tower.current_health == 22, "Iron Skin adds health at once")
	check(not tower.unlock("vitality_1"), "only once")
	check(tower.refund_block_reason("vitality_1") == "Refunds only between rounds", "no refund mid round")
	tower.level = 3
	tower.unlock("vitality_2")
	gm.state = ROUND_WON
	check(tower.refund_block_reason("vitality_1") == "Refund Iron Skin II first", "branches are given back from the end")
	check(tower.refund("vitality_2") and tower.refund("vitality_1"), "both refunded")
	check(tower.skill_points == 3 and tower.max_health == 20 and tower.current_health == 20, "points and health come back")
	gm.state = PLAYER_TURN

	print("-- the screen")
	await press(KEY_K)
	await frames(3)
	check(screen.is_open() and paused, "K opens it and the game waits")
	var on_screen := true
	for id in skills.ALL:
		on_screen = on_screen and Rect2(0, 0, 1920, 1080).has_point(screen.node_position(id))
	check(on_screen, "the whole tree fits")
	await click(screen.node_position("vitality_1"))
	check(tower.has_skill("vitality_1") and tower.skill_points == 2, "clicking a skill learns it")
	await press(KEY_SPACE)
	await frames(5)
	check(gm.state == PLAYER_TURN and screen.is_open(), "Space does not end the turn behind it")
	await press(KEY_K)
	await frames(3)
	check(not screen.is_open() and not paused, "K closes it")
	await press(KEY_K)
	await click(screen.close_button.get_global_rect().get_center())
	check(not screen.is_open() and not paused, "so does the X")
	forget_all()

	print("-- attack damage")
	await clear_board()
	learn(["might_1", "might_2"])
	var armored = await place_enemy(BISHOP, 4, 0)
	armored.current_health = 5
	await shoot(C_BISHOP, armored)
	check(armored.current_health == 3, "Sharp Vengeance: 2 damage (%d)" % armored.current_health)
	await clear_board()
	var knight = await place_enemy(KNIGHT, 4, 0)
	knight.current_health = 5
	knight.evade_probability = 0.0
	await shoot(C_KNIGHT, knight)
	check(knight.current_health == 2, "Knightbreaker: 3 against a knight (%d)" % knight.current_health)

	print("-- area damage")
	await clear_board()
	learn(["might_3", "might_4", "might_5", "might_6"])
	var target = await place_enemy(PAWN, 6, 0)
	target.current_health = 5
	var ball = cm.get_card_resource(C_CANNON).cannonball(grid.axial_to_world(6, 0))
	var base: int = cm.get_card_resource(C_CANNON).melee_damage
	check(ball.damage == base + 1, "Blast Mastery adds 1 to the cannonball")
	await secs(2.0)
	await clear_board()
	var dirt: Vector2i = grid.get_all_dirt_tiles()[0]
	var mined = await place_enemy(PAWN, dirt.x, dirt.y)
	mined.current_health = 5
	cm.get_card_resource(C_MINES).landmines()
	check(mined.current_health == 5 - cm.get_card_resource(C_MINES).melee_damage - 1, "Siegebreaker adds 1 to landmines")
	await secs(1.0)

	print("-- moat and spikes")
	await clear_board()
	learn(["protection_1", "protection_2", "protection_3", "protection_4"])
	var bather = await place_enemy(PAWN, 2, 0)
	bather.current_health = 5
	cm.get_card_resource(C_MOAT).moat()
	check(bather.current_health == 5 - cm.get_card_resource(C_MOAT).melee_damage - 1, "Drowning Grounds adds 1 to the moat")
	await clear_board()
	var attacker = await place_enemy(PAWN, 2, 0)
	attacker.current_health = 5
	var health: int = tower.current_health
	await end_turn()
	await secs(0.5)
	check(tower.current_health == health - 1 and attacker.current_health == 3, "the attacker takes 2 from the spikes (%d)" % attacker.current_health)

	print("-- actions, discards and hand")
	forget_all()
	await clear_board()
	check(cm.max_actions() == 2 and cm.max_discards() == 1 and cm.hand_size() == 5, "2 actions, 1 discard, 5 cards")
	learn(["tactician_1", "tactician_2", "discard_1", "discard_2", "intellect_1", "intellect_2", "intellect_5"])
	check(cm.max_actions() == 4 and cm.max_discards() == 3, "4 actions and 3 discards")
	check(cm.card_grid_slots.size() == 6, "Battle Planning opens a sixth place")
	cm.setup_round(cm.deck) # the cases above used the cards up
	await end_turn()
	await secs(1.5)
	check(cm.player_hand.size() == 6, "and it is filled next turn (%d)" % cm.player_hand.size())
	check(hud.actions_label.text == "Actions: 4/4", "the screen says so: " + hud.actions_label.text)
	var right: float = cm.player_hand.map(func(c): return c.get_global_rect().end.x).max()
	check(right < hud.discard_button.get_global_rect().position.x, "six cards still fit")
	root.content_scale_size = Vector2i(1280, 720)
	root.size = Vector2i(1280, 720)
	await frames(5)
	var left: float = cm.player_hand.map(func(c): return c.get_global_rect().position.x).min()
	right = cm.player_hand.map(func(c): return c.get_global_rect().end.x).max()
	check(left > hud.get_node("DeckPile").get_global_rect().end.x and right < hud.discard_button.get_global_rect().position.x,
			"and stay clear of the piles in a 1280 window (%d to %d)" % [left, right])
	root.content_scale_size = Vector2i(1920, 1080)
	root.size = Vector2i(1920, 1080)
	await frames(5)

	print("-- experience and repairs")
	check(tower.xp_bonus_percent == 30, "two Fast Learners: +30%")
	learn(["medic_1", "medic_2"])
	await clear_board()
	tower.current_health = 10
	await end_turn()
	check(tower.current_health == 12, "Field Medic repairs 2 each turn (%d)" % tower.current_health)

	print("-- between rounds")
	forget_all()
	tower.skill_points = 2
	for enemy in em.enemies_in_play.duplicate():
		enemy.take_damage(100)
	em.bag.clear()
	await secs(1.0)
	check(gm.state == ROUND_WON and screen.is_open(), "it opens by itself after a win with points to spend")
	await press(KEY_K)
	var points: int = tower.skill_points
	await press(KEY_SPACE)
	await wait_for_player_turn()
	check(gm.round_number == 2 and tower.skill_points >= points and points >= 2, "the next round starts with them unspent")

	print("-- a new game")
	learn(["vitality_1"])
	gm.restart()
	await frames(5)
	game = current_scene
	bind_nodes()
	await wait_for_player_turn()
	check(tower.skills.is_empty() and tower.skill_points == 0 and tower.level == 1 and tower.xp() == 0, "starts from nothing")
	check(tower.max_health == 20 and cm.max_actions() == 2, "with the basic numbers")
