extends "res://tests/game_test_base.gd"

# Step 4 of the plan: the tower's health is on screen and the game can be lost.
#   godot --headless --path . -s res://tests/defeat_test.gd

const GAME_OVER = 6

func run_tests() -> void:
	print("-- health on screen")
	await frames(3)
	check(hud.health_label.text == "Tower health: 20/20", "full health is shown")
	tower.damage_player(3)
	await frames(3)
	check(hud.health_label.text == "Tower health: 17/20", "damage is shown")
	check(not hud.game_over_screen.visible, "no game over while the tower stands")

	print("-- defeat during the enemies turn")
	await clear_board()
	for q in [2, 3]:
		await place_enemy(PAWN, q, 0)
	await place_enemy(PAWN, -2, 0)
	var moat = await give_card(C_MOAT)
	var attack = await give_card(C_PAWN)
	await click_card(attack)
	tower.current_health = 1
	await press(KEY_SPACE)
	await secs(6.0)
	check(gm.state == GAME_OVER, "the game ends at 0")
	check(tower.current_health == 0, "health does not go below 0")
	check(hud.health_label.text == "Tower health: 0/20", "and 0 is shown")
	check(hud.game_over_screen.visible, "the game over screen is up")

	print("-- nothing else happens")
	var enemies: int = em.enemies_in_play.size()
	await press(KEY_SPACE)
	await secs(2.0)
	check(gm.state == GAME_OVER and em.enemies_in_play.size() == enemies, "Space does nothing and no wave arrives")
	await click_card(attack)
	await click_card(moat, MOUSE_BUTTON_RIGHT)
	check(cm.currently_selected_card == null and cm.cards_for_discard.is_empty(), "cards cannot be selected or marked")

	print("-- restart")
	var old_game = game
	await click(hud.restart_button.get_global_rect().get_center())
	for i in 600:
		if current_scene != null and current_scene != old_game: break
		await process_frame
	check(current_scene != null and current_scene != old_game, "the button loads a fresh game")
	game = current_scene
	bind_nodes()
	await wait_for_player_turn()
	await secs(1.0)
	check(tower.current_health == 20 and not hud.game_over_screen.visible, "full health, no game over screen")
	check(em.enemies_in_play.size() == 3, "one opening wave")
	check(cm.player_hand.size() == 5 and cm.draw_pile.size() == cm.deck.card_types().size() - 5, "a new hand from a full deck")
	check(cm.actions_used == 0 and cm.discard_pile.is_empty(), "no actions spent, empty discard pile")
	await end_turn()
	check(gm.state == PLAYER_TURN and em.enemies_in_play.size() == 6, "and it plays on")
