extends "res://tests/game_test_base.gd"

# Step 13 of the plan: main menu, options and save slots.
#   godot --headless --path . -s res://tests/save_test.gd

const ROUND_WON = 7
const GAME_OVER = 6

var save_game
var menu

func wait_scene(scene_name: String) -> void:
	for i in 600:
		await process_frame
		if current_scene != null and current_scene.name == scene_name: break
	await frames(3)
	if scene_name == "Game":
		game = current_scene
		bind_nodes()
		menu = game.get_node("Menu")
		em.laser_chance = 0.0
		await wait_for_player_turn()
		await secs(1.0)
	else:
		menu = current_scene

func push(text: String) -> void:
	await frames(2)
	var button: Button = menu.find_button(text)
	if button == null:
		check(false, "there is a button \"%s\"" % text)
		return
	await click(button.get_global_rect().get_center())
	await frames(3)

func ctrl(keycode: int) -> void:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.ctrl_pressed = true
	event.pressed = true
	root.push_input(event, true)
	await frames(3)

func state_of_player() -> Array:
	return [gm.round_number, tower.level, tower.xp_hundredths, tower.skill_points,
			Array(tower.skills), tower.max_health, tower.current_health]

func deck_now() -> Array:
	var cards: Array = cm.draw_pile + cm.discard_pile + cm.player_hand.map(func(c): return int(c.card_type))
	cards.sort()
	return cards

func win() -> void:
	for enemy in em.enemies_in_play.duplicate():
		enemy.take_damage(100)
	em.bag.clear()
	await secs(1.0)

func put_file(slot_name: String, text: String) -> void:
	var file := FileAccess.open(save_game.path(slot_name), FileAccess.WRITE)
	file.store_string(text)
	file.close()

func run_tests() -> void:
	save_game = load("res://scripts/save.gd")
	check(not save_game.dir.begins_with("user://"), "the test saves are not the real ones: " + save_game.dir)

	print("-- without a slot")
	await ctrl(KEY_S)
	check(hud.message_label.text.begins_with("No save slot") and save_game.list().is_empty(), "nothing is written")

	print("-- main menu")
	change_scene_to_file("res://scenes/MainMenu.tscn")
	await wait_scene("MainMenu")
	check(menu.find_button("Continue") == null and menu.find_button("New game") != null, "no Continue without saves")
	await push("Load game")
	check(menu.find_button("Back") != null, "an empty load list")
	await press(KEY_ESCAPE)
	check(menu.page == "root", "Esc goes back")
	await push("New game")
	menu.name_field.text = "  Ana:/\\*?  "
	await push("Start")
	await wait_scene("Game")
	check(save_game.slot == "Ana" and save_game.exists("Ana"), "the name is cleaned and the slot created")
	check(not paused and gm.round_number == 1 and tower.level == 1, "a new game")

	print("-- saved between rounds")
	tower.level = 6
	tower.skill_points = 9
	for id in ["might_1", "might_2", "might_3", "vitality_1", "intellect_1"]:
		tower.unlock(id)
	tower.gain_xp(7)
	await win()
	check(save_game.read("Ana").data.round == 2, "winning saves the next round")
	var screen = game.get_node("SkillScreen")
	tower.unlock("medic_1")
	await press(KEY_K)
	check(not screen.is_open() and save_game.read("Ana").data.skills.has("medic_1"), "closing the tree saves what was spent")
	await press(KEY_SPACE)
	await wait_for_player_turn()
	await secs(1.0)
	var kept := state_of_player()
	var deck := deck_now()
	check(kept[0] == 2 and deck.has(C_CANNON), "round 2, with the Cannonball in the deck")

	print("-- continue")
	await press(KEY_ESCAPE)
	check(menu.is_open() and paused, "Esc pauses")
	await push("Main menu")
	await wait_scene("MainMenu")
	check(save_game.slot == "", "no slot in the main menu")
	await push("Continue")
	await wait_scene("Game")
	check(state_of_player() == kept, "everything is back %s" % [state_of_player()])
	check(deck_now() == deck and tower.has_skill("might_2"), "with its deck and Knightbreaker")

	print("-- loading drops what the session added")
	tower.unlock("vitality_2")
	tower.gain_xp(30)
	await ctrl(KEY_O)
	await wait_scene("Game")
	check(state_of_player() == kept, "Ctrl+O goes back to the save")

	print("-- saving by hand")
	tower.gain_xp(3)
	tower.current_health = 15
	var by_hand := state_of_player()
	await ctrl(KEY_S)
	check(hud.message_label.text == "Game saved", "Ctrl+S says so")
	await ctrl(KEY_O)
	await wait_scene("Game")
	check(state_of_player() == by_hand, "and keeps health and experience %s" % [state_of_player()])

	print("-- the pause stops the enemies")
	await press(KEY_SPACE)
	await frames(3)
	await press(KEY_ESCAPE)
	var before: Array = em.enemies_in_play.map(func(e): return e.current_tile)
	var health: int = tower.current_health
	await secs(3.0)
	check(em.enemies_in_play.map(func(e): return e.current_tile) == before and tower.current_health == health, "nothing moves while paused")
	await press(KEY_K)
	check(not game.get_node("SkillScreen").is_open(), "K does nothing over the menu")
	await press(KEY_ESCAPE)
	check(not menu.is_open() and not paused, "Esc again resumes")
	await wait_for_player_turn()
	check(gm.state == PLAYER_TURN, "and the turn finishes")

	print("-- another slot starts clean")
	await press(KEY_ESCAPE)
	await push("New game")
	menu.name_field.text = "Ana"
	await push("Start")
	check(menu.message.text.contains("already a save"), "a name is not overwritten")
	menu.name_field.text = ""
	await push("Start")
	await wait_scene("Game")
	check(save_game.slot == "Save 1" and tower.skills.is_empty() and tower.level == 1 and tower.xp() == 0, "a default name, nothing inherited")
	check(tower.max_health == 20 and save_game.read("Ana").data.round == 2, "the other save is untouched")

	print("-- loading while the enemies move")
	await press(KEY_SPACE)
	await frames(3)
	await press(KEY_ESCAPE)
	await push("Load game")
	await push("Ana  -  round 2, level %d" % kept[1])
	await wait_scene("Game")
	await secs(2.0)
	check(state_of_player() == by_hand and gm.state == PLAYER_TURN, "loads cleanly")

	print("-- bad saves")
	var good := FileAccess.get_file_as_string(save_game.path("Ana"))
	put_file("broken", "{ this is not json")
	put_file("empty", "")
	put_file("old", "{\"round\": 3}")
	put_file("new", good.replace("\"version\": 1", "\"version\": 99"))
	put_file("cut", good.left(good.length() / 2))
	put_file("odd", good.replace("might_1", "no_such_skill"))
	put_file("gone", good)
	await press(KEY_ESCAPE)
	await push("Load game")
	DirAccess.remove_absolute(save_game.path("gone"))
	var expected := {"broken": "damaged", "empty": "damaged", "cut": "damaged", "odd": "damaged",
			"old": "older version", "new": "newer version", "gone": "not found"}
	for slot_name in expected:
		menu.load_slot(slot_name)
		check(menu.message.text.contains(expected[slot_name]) and menu.is_open(), "%s: %s" % [slot_name, menu.message.text])
	check(menu.find_button("broken  -  cannot be loaded") != null, "bad saves are listed as such")
	await push("broken  -  cannot be loaded")
	check(menu.message.text.contains("damaged") and save_game.slot == "Ana", "clicking one only shows the message")
	check(save_game.read("Ana").has("data") and save_game.read("Save 1").has("data"), "the good slots are still there")
	await press(KEY_ESCAPE)
	await push("Main menu")
	await wait_scene("MainMenu")
	check(menu.message.text.contains("cannot be read"), "the main menu warns: " + menu.message.text)
	check(save_game.latest() == "Save 1" or save_game.latest() == "Ana", "Continue skips the bad ones")

	print("-- sound")
	var sound := AudioServer.get_bus_index("Sound")
	var music := AudioServer.get_bus_index("Music")
	check(sound > 0 and music > 0, "there are two buses")
	await push("Sound: ON")
	check(AudioServer.is_bus_mute(sound) and not AudioServer.is_bus_mute(music), "Sound OFF mutes the sounds only")
	check(not save_game.is_on("Sound") and save_game.is_on("Music"), "and is remembered")
	await push("Continue")
	await wait_scene("Game")
	check(AudioServer.is_bus_mute(sound) and root.get_node("Audio").voices.all(func(v): return v.bus == &"Sound"), "the game's sounds use that bus")

	print("-- retry the round")
	var at_start := state_of_player()
	tower.gain_xp(20)
	tower.damage_player(100)
	await frames(3)
	check(gm.state == GAME_OVER and hud.restart_button.text == "Retry round", "the button says Retry round")
	await ctrl(KEY_S)
	check(save_game.read(save_game.slot).data.health > 0, "a fallen tower is not saved")
	await click(hud.restart_button.get_global_rect().get_center())
	await frames(5)
	await wait_scene("Game")
	check(state_of_player() == at_start, "the round is retried from the save %s %s" % [state_of_player(), at_start])
