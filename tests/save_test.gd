extends "res://tests/game_test_base.gd"

# Step 13 of the plan: main menu, options and save slots.
#   godot --headless --path . -s res://tests/save_test.gd

const ROUND_WON = 7
const GAME_OVER = 6
const ROUND_START_MESSAGE = "Game saved - loading returns to the start of this round"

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
			tower.skills.duplicate(), tower.max_health, tower.current_health]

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
	check(not screen.is_open() and save_game.read("Ana").data.skills.has("medic_1"), "what is spent on the victory screen is saved")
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

	print("-- saving mid-round keeps how the round started")
	await spend_mid_round()
	await ctrl(KEY_S)
	check(hud.message_label.text == ROUND_START_MESSAGE, "Ctrl+S says where loading returns")
	check_file("Ana", kept)
	await ctrl(KEY_O)
	await wait_scene("Game")
	check_round_start("Ctrl+S, Ctrl+O", kept, deck)

	print("-- Save game in the pause menu, then the load list")
	await spend_mid_round()
	await press(KEY_ESCAPE)
	await push("Save game")
	check(menu.message.text == ROUND_START_MESSAGE, "the menu says so too")
	await push("Load game")
	await push("Ana  -  round 2, level %d" % kept[1])
	await wait_scene("Game")
	check_round_start("Save game, load list", kept, deck)

	print("-- quitting mid-round, then Continue")
	await spend_mid_round()
	await press(KEY_ESCAPE)
	await push("Main menu")
	await wait_scene("MainMenu")
	await push("Continue")
	await wait_scene("Game")
	check_round_start("leaving and Continue", kept, deck)

	print("-- saving twice does not move the round start")
	for i in 2:
		await spend_mid_round()
		await ctrl(KEY_S)
		await ctrl(KEY_O)
		await wait_scene("Game")
	check_round_start("two rounds of save and load", kept, deck)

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
	check(state_of_player() == kept and gm.state == PLAYER_TURN, "loads cleanly")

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
	var deck_at_start := deck_now()
	await spend_mid_round()
	await ctrl(KEY_S)
	tower.damage_player(100)
	await frames(3)
	check(gm.state == GAME_OVER and hud.restart_button.text == "Retry round", "the button says Retry round")
	await ctrl(KEY_S)
	check(save_game.read(save_game.slot).data.health > 0, "a fallen tower is not saved")
	await click(hud.restart_button.get_global_rect().get_center())
	await frames(5)
	await wait_scene("Game")
	check(state_of_player() == at_start, "the round is retried from the save %s %s" % [state_of_player(), at_start])
	check(deck_now() == deck_at_start, "with the deck of the round")

	await test_victory_screen()
	await test_old_mid_round_save()
	await test_delete()

# Wins XP, levels and points, spends them and takes damage
func spend_mid_round() -> void:
	tower.gain_xp(60)
	tower.skill_points += 8
	var learnt := tower.skills.size() as int
	for id in ["vitality_1", "vitality_2", "protection_1", "intellect_1", "intellect_3"]:
		tower.unlock(id)
	check(tower.skills.size() >= learnt + 3 and tower.has_skill("intellect_3"), "set-up: skills were bought, one with a card")
	tower.damage_player(6)
	await frames(2)

func check_round_start(way: String, expected: Array, deck: Array) -> void:
	check(state_of_player() == expected, "%s: nothing gained %s" % [way, state_of_player()])
	check(deck_now() == deck, "%s: the same deck" % way)

func check_file(slot_name: String, expected: Array) -> void:
	var data: Dictionary = save_game.read(slot_name).data
	var stored := [int(data.round), int(data.level), int(data.xp_hundredths), int(data.skill_points), data.skills, int(data.health)]
	check(stored == [expected[0], expected[1], expected[2], expected[3], expected[4], expected[6]], "the file holds the round start %s" % [stored])

# What is learnt or refunded between rounds is kept, however the screen is left
func test_victory_screen() -> void:
	print("-- the victory screen")
	var screen = game.get_node("SkillScreen")
	var slot_name: String = save_game.slot
	tower.skill_points += 4
	await win()
	if not screen.is_open(): await press(KEY_K)
	check(screen.is_open(), "the tree is open")
	var round_won: int = gm.round_number
	tower.unlock("vitality_1")
	tower.unlock("intellect_1")
	var data: Dictionary = save_game.read(slot_name).data
	check(data.round == round_won + 1 and data.skills.has("vitality_1"), "learning is saved with the tree still open")
	tower.refund("vitality_1")
	data = save_game.read(slot_name).data
	check(not data.skills.has("vitality_1") and data.skills.has("intellect_1") and data.skill_points == tower.skill_points, "so is a refund")
	await press(KEY_K)
	await ctrl(KEY_S)
	check(hud.message_label.text == "Game saved - loading starts the next round", "saying so")
	var learnt: Array = Array(tower.skills)
	var points: int = tower.skill_points
	await ctrl(KEY_O)
	await wait_scene("Game")
	check(gm.round_number == round_won + 1 and Array(tower.skills) == learnt and tower.skill_points == points, "and loading keeps it")

# A save from before this change may hold mid-round health; it loads as written
func test_old_mid_round_save() -> void:
	print("-- a save in the same format written mid-round")
	put_file("Earlier", "{\"version\": 1, \"saved_at\": 1.0, \"round\": 2, \"health\": 15, \"xp_hundredths\": 1700, \"level\": 2, \"skill_points\": 1, \"skills\": []}")
	await press(KEY_ESCAPE)
	await push("Load game")
	await push("Earlier  -  round 2, level 2")
	await wait_scene("Game")
	check(state_of_player() == [2, 2, 1700, 1, [], 20, 15], "loads %s" % [state_of_player()])
	await ctrl(KEY_S)
	check_file("Earlier", [2, 2, 1700, 1, [], 20, 15])

func row_delete(text: String) -> void:
	await frames(2)
	var button: Button = menu.find_button(text)
	if button == null:
		check(false, "there is a row \"%s\"" % text)
		return
	var other: Button = button.get_parent().get_child(1)
	var scroll: ScrollContainer = button.get_parent().get_parent().get_parent()
	scroll.ensure_control_visible(other)
	await frames(3)
	await click(other.get_global_rect().get_center())
	await frames(3)

func contents() -> Dictionary:
	var files := {}
	for file in DirAccess.get_files_at(save_game.dir):
		if file.begins_with("slot_"):
			files[file] = FileAccess.get_file_as_string(save_game.dir.path_join(file))
	return files

func dated(at: float, round_number: int) -> String:
	return JSON.stringify({"version": 1, "saved_at": at, "round": round_number, "health": 20,
			"xp_hundredths": 0, "level": 1, "skill_points": 0, "skills": []})

func test_delete() -> void:
	print("-- deleting")
	await press(KEY_ESCAPE)
	await push("Main menu")
	await wait_scene("MainMenu")
	wipe_test_saves()
	DirAccess.make_dir_recursive_absolute(save_game.dir)
	put_file("Old one", dated(100.0, 2))
	put_file("Newest", dated(300.0, 4))
	put_file("Middle", dated(200.0, 3))
	put_file("broken", "{ nope")
	put_file("ancient", "{\"round\": 3}")
	menu.show_page("root")
	await push("Load game")
	var before := contents()

	await row_delete("Newest  -  round 4, level 1")
	check(menu.page == "delete" and menu.column.get_child(1).text.contains("\"Newest\""), "the question names the slot")
	await push("Cancel")
	check(menu.page == "load" and contents() == before, "Cancel deletes nothing")
	await row_delete("Newest  -  round 4, level 1")
	await press(KEY_ESCAPE)
	check(menu.page == "load" and contents() == before, "neither does Esc")

	for row in ["broken  -  cannot be loaded", "ancient  -  cannot be loaded", "Newest  -  round 4, level 1"]:
		var file: String = "slot_%s.json" % row.get_slice("  -", 0)
		await row_delete(row)
		await push("Delete save")
		before.erase(file)
		check(menu.page == "load" and contents() == before, "only %s is gone" % file)
	await press(KEY_ESCAPE)
	check(save_game.latest() == "Middle", "Continue now means the next newest")
	await push("Continue")
	await wait_scene("Game")
	check(save_game.slot == "Middle" and gm.round_number == 3, "and loads it")

	print("-- deleting the game being played")
	await press(KEY_ESCAPE)
	await push("Load game")
	await row_delete("Middle  -  round 3, level 1")
	await push("Delete save")
	check(save_game.slot == "" and not save_game.exists("Middle"), "it has no slot now")
	await press(KEY_ESCAPE)
	await press(KEY_ESCAPE)
	await win()
	check(not save_game.exists("Middle"), "winning does not bring it back")

	print("-- deleting the last one")
	if game.get_node("SkillScreen").is_open():
		await press(KEY_K)
	await press(KEY_ESCAPE)
	await push("Main menu")
	await wait_scene("MainMenu")
	await push("Load game")
	await row_delete("Old one  -  round 2, level 1")
	await push("Delete save")
	check(menu.find_button("Back") != null and save_game.list().is_empty(), "the list is empty")
	await press(KEY_ESCAPE)
	check(menu.find_button("Continue") == null, "no Continue")
	await push("New game")
	menu.name_field.text = "Middle"
	await push("Start")
	await wait_scene("Game")
	check(save_game.slot == "Middle" and gm.round_number == 1, "the name can be used again")
