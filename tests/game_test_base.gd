extends SceneTree

# Shared helpers for the headless tests. Each test extends this file and overrides run_tests().
# Class names are avoided on purpose: naming one would compile it before the autoloads exist.

const PLAYER_TURN = 2
const PAWN = 0
const KNIGHT = 1
const BISHOP = 2
const QUEEN = 3
const KING = 4
const C_PAWN = 0
const C_KNIGHT = 1
const C_BISHOP = 2
const C_KING = 3
const C_QUEEN = 4
const C_HALO = 5
const C_MOAT = 6
const C_CANNON = 7
const C_MINES = 8
const C_FOG = 9

var game
var gm
var cm
var em
var tower
var cam
var hud
var grid
var failures: int = 0

func _initialize() -> void:
	_start()

func _start() -> void:
	Engine.time_scale = 5.0
	# Headless windows are 64x64, which would break every screen position
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	root.content_scale_size = Vector2i(1920, 1080)
	root.size = Vector2i(1920, 1080)
	await process_frame
	use_test_saves()
	await load_game()
	await run_tests()
	wipe_test_saves()
	print("%d failure(s)" % failures)
	quit(1 if failures else 0)

func run_tests() -> void:
	pass

# Saves and settings go to a fresh folder of this run, never to the real ones
func use_test_saves() -> void:
	var folder := OS.get_environment("TEMP")
	if folder == "": folder = "/tmp"
	var save_game = load("res://scripts/save.gd")
	save_game.dir = folder.path_join("tlt_test_saves_%d" % OS.get_process_id())
	wipe_test_saves()

func wipe_test_saves() -> void:
	var dir: String = load("res://scripts/save.gd").dir
	if not DirAccess.dir_exists_absolute(dir): return
	for file in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(file))
	DirAccess.remove_absolute(dir)

func load_game() -> void:
	game = load("res://scenes/game.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	await process_frame
	bind_nodes()
	em.laser_chance = 0.0 # queens only charge when a test asks for it
	await wait_for_player_turn()
	# The cards fly in one at a time, and a headless frame can be long
	for i in 600:
		if cm.player_hand.size() >= cm.hand_size(): break
		await process_frame
	await secs(1.0)

func bind_nodes() -> void:
	gm = game.get_node("GameManager")
	cm = game.get_node("CardManager")
	em = game.get_node("EnemyManager")
	tower = game.get_node("PlayerTower")
	cam = game.get_node("Camera3D")
	hud = game.get_node("HUD")
	grid = game.get_node("World/HexGrid")

func check(ok: bool, what: String) -> void:
	print("PASS  " if ok else "FAIL  ", what)
	if not ok: failures += 1

func frames(n: int) -> void:
	for i in n:
		await process_frame

func secs(s: float) -> void:
	await create_timer(s).timeout

func wait_for_player_turn() -> void:
	for i in 100000:
		if gm.state == PLAYER_TURN: return
		await process_frame
	check(false, "control came back to the player")

func press(keycode: int) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = keycode
		event.physical_keycode = keycode
		event.pressed = pressed
		root.push_input(event, true)
	await process_frame

func end_turn() -> void:
	await press(KEY_SPACE)
	await wait_for_player_turn()

func click(pos: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = pos
	motion.global_position = pos
	root.push_input(motion, true)
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = button
		event.position = pos
		event.global_position = pos
		event.pressed = pressed
		root.push_input(event, true)
		await process_frame

# Empties board, hand and fog so each case starts from a known position
func clear_board() -> void:
	cm.end_turn()
	cm.actions_used = 0
	cm.discards_used = 0
	for enemy in em.enemies_in_play:
		enemy.free()
	em.enemies_in_play.clear()
	# Keep enemies to come, so an empty board does not win the round mid-test
	while em.bag.size() < 30:
		em.bag.append(PAWN)
	for card in cm.player_hand.duplicate():
		cm.remove_card_from_grid(card)
		card.free()
	for fog in get_nodes_in_group("fog"):
		fog.free()
	for moat_tile in grid.moat_tiles.keys():
		grid.set_tile_as_moat(moat_tile, false)
	await frames(3)

func place_enemy(cls: int, q: int, r: int):
	em.spawn_enemy_of_class(cls)
	var enemy = em.enemies_in_play.back()
	await secs(0.8) # the drop animation would override the position
	enemy.current_tile = Vector2i(q, r)
	enemy.position = grid.axial_to_world(q, r)
	await physics_frame
	await physics_frame
	return enemy

func give_card(type: int):
	# A full hand makes room by dropping its first card
	if cm.get_next_available_slot() < 0:
		var old = cm.player_hand[0]
		cm.remove_card_from_grid(old)
		old.free()
	var slot: int = cm.get_next_available_slot()
	await cm.draw_card_to_slot(type, slot)
	await frames(2)
	return cm.card_grid_slots[slot]["card"]

func in_hand(card) -> bool:
	return is_instance_valid(card) and cm.player_hand.has(card)

func dead(enemy) -> bool:
	return not is_instance_valid(enemy) or enemy.current_health <= 0

func click_card(card, button := MOUSE_BUTTON_LEFT) -> void:
	await click(card.get_global_rect().get_center(), button)

func screen_pos(enemy) -> Vector2:
	return cam.unproject_position(enemy.global_position + Vector3(0, 0.5, 0))

func click_enemy(enemy) -> void:
	await click(screen_pos(enemy))
