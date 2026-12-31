extends "res://tests/game_test_base.gd"

# Step 14 of the plan: sounds and music, and the two switches.
#   godot --headless --path . -s res://tests/audio_test.gd

var audio
var heard: Array = []

func asked(sound: String) -> bool:
	var found := heard.has(sound)
	heard.clear()
	return found

func run_tests() -> void:
	audio = root.get_node("Audio")
	audio.requested.connect(func(sound): heard.append(sound))

	print("-- the files")
	check(audio.SOUNDS.values().all(func(s): return s != null and s.get_length() > 0.0), "every sound loads")
	check(audio.SONGS.size() == 2 and audio.music.playing and audio.music.stream.loop, "one of two songs plays and loops")

	print("-- each action asks for its sound")
	await clear_board()
	var pawn = await place_enemy(PAWN, 8, 0)
	heard.clear()
	var card = await give_card(C_PAWN)
	await click_card(card)
	check(asked("select"), "choosing a card")
	await click_card(card)
	heard.clear()
	await click_card(card, MOUSE_BUTTON_RIGHT)
	check(asked("select"), "marking it to discard")
	await click_card(card, MOUSE_BUTTON_RIGHT)

	heard.clear()
	await end_turn()
	check(heard.has("move") and heard.has("impact"), "pieces moving and landing %s" % [heard])

	await clear_board()
	var knight = await place_enemy(KNIGHT, 6, 0)
	heard.clear()
	em.knight_evade(knight)
	check(asked("dodge"), "a dodge")

	var armored = await place_enemy(PAWN, -6, 0)
	armored.set_variant(3)
	heard.clear()
	armored.take_damage(1)
	check(asked("armor"), "armor blocking a hit")

	var queen = await place_enemy(QUEEN, 0, 7)
	heard.clear()
	queen.start_charging()
	check(asked("charge"), "the queen charging")
	em.fire_laser(queen)
	check(heard.has("laser") and heard.has("impact"), "her shot, and the tower taking it")

	heard.clear()
	cm.get_card_resource(C_MOAT).moat()
	check(asked("moat"), "digging the moat")
	cm.get_card_resource(C_FOG).new_fog_cloud()
	check(asked("fog"), "a fog cloud")

	print("-- switched off")
	var save_game = load("res://scripts/save.gd")
	var sound := AudioServer.get_bus_index("Sound")
	var music := AudioServer.get_bus_index("Music")
	save_game.set_on("Sound", false)
	save_game.set_on("Music", false)
	check(AudioServer.is_bus_mute(sound) and AudioServer.is_bus_mute(music), "both buses are muted")
	var all: Array = audio.voices + [audio.music]
	check(all.all(func(p): return p.bus == &"Sound" or p.bus == &"Music"), "and every player is on one of them")
	save_game.set_on("Sound", true)
	save_game.set_on("Music", true)
	check(not AudioServer.is_bus_mute(sound) and audio.music.volume_db == audio.MUSIC_DB, "switching back keeps the volume")
