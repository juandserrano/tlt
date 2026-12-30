extends "res://tests/game_test_base.gd"

# Step 15 of the plan: round transition, shake, zoom, card animations, cursor.
#   godot --headless --path . -s res://tests/polish_test.gd

const ROUND_WON = 7

func wheel(button: int) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = button
		event.position = Vector2(960, 300)
		event.pressed = pressed
		root.push_input(event, true)
	await frames(2)

func run_tests() -> void:
	print("-- wheel zoom")
	var normal: float = cam.fov
	await wheel(MOUSE_BUTTON_WHEEL_UP)
	await secs(1.0)
	check(cam.fov == normal - cam.FOV_STEP, "the wheel brings the board closer")
	for i in 20:
		await wheel(MOUSE_BUTTON_WHEEL_UP)
	await secs(3.0)
	check(cam.fov == cam.FOV_CLOSE, "down to a limit")
	for i in 20:
		await wheel(MOUSE_BUTTON_WHEEL_DOWN)
	await secs(3.0)
	check(cam.fov == cam.FOV_FAR, "and out to another")
	cam.fov_target = normal
	await secs(3.0)

	print("-- shake")
	tower.damage_player(1)
	check(cam.shake_strength > 0.0, "a hit on the tower shakes the view")
	await secs(1.0)
	check(cam.shake_strength == 0.0 and cam.h_offset == 0.0 and cam.v_offset == 0.0, "which then settles exactly where it was")

	print("-- cards")
	await clear_board()
	var card = await give_card(C_PAWN)
	check(card.position == card.base_position, "a drawn card ends in its place")
	var before: int = hud.reshuffles
	cm.draw_pile.clear()
	cm.discard_pile.assign([C_PAWN, C_BISHOP, C_PAWN, C_BISHOP, C_PAWN])
	for held in cm.player_hand.duplicate():
		cm.remove_card_from_grid(held)
		held.free()
	await cm.fill_hand()
	check(hud.reshuffles == before + 1 and cm.player_hand.size() == 5, "the reshuffle is shown and the hand fills")

	print("-- the cursor")
	var cursor = root.get_node("Cursor")
	check(cursor.up.get_size() == Vector2(64, 64) and cursor.down != null, "both cursor images load")

	print("-- round transition")
	var home: Vector3 = tower.position
	var old_seed: int = grid.noise.seed
	for enemy in em.enemies_in_play.duplicate():
		enemy.take_damage(100)
	em.bag.clear()
	await secs(1.0)
	check(gm.state == ROUND_WON, "round won")
	await press(KEY_SPACE)
	await frames(2)
	check(gm.transitioning and gm.round_number == 1, "Space starts the transition, not yet the round")
	await press(KEY_SPACE)
	await press(KEY_K)
	check(not game.get_node("SkillScreen").is_open(), "nothing answers while it runs")
	await wait_for_player_turn()
	for i in 600:
		if not gm.transitioning: break
		await process_frame
	await secs(1.0)
	check(not gm.transitioning and gm.round_number == 2 and grid.noise.seed != old_seed, "it ends on round 2, a new map")
	check(tower.position == home and cam.slide == 0.0 and cam.h_offset == 0.0, "tower and view back in place")
	check(cm.can_act() and em.enemies_in_play.size() == 4, "and control is the player's again")
