extends SceneTree

# Headless test for the turn loop. Run from the project root:
#   godot --headless --path . -s res://tests/turn_test.gd

# Mirrors GameManager.GameState (naming the class here would compile it before the autoloads exist)
const SPAWNING = 1
const PLAYER_TURN = 2
const RESOLVE = 3
const ENEMIES_TURN = 4
const FULL_CYCLE = [RESOLVE, ENEMIES_TURN, SPAWNING, PLAYER_TURN]
# Game seconds, far longer than the old 8 s round and 20 s spawn timers
const IDLE_SECONDS = 60.0

var gm
var card_manager
var enemy_manager
var spawned: int = 0
var failures: int = 0

func _initialize() -> void:
	_run()

func check(ok: bool, what: String) -> void:
	print("PASS  " if ok else "FAIL  ", what)
	if not ok: failures += 1

func press_space() -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_SPACE
		event.physical_keycode = KEY_SPACE
		event.pressed = pressed
		root.push_input(event)

func idle() -> void:
	await create_timer(IDLE_SECONDS).timeout

# Records each phase change until control returns to the player
func follow_turn(spam_space: bool) -> Array:
	var seen: Array = [gm.state]
	for i in 100000:
		if gm.state == PLAYER_TURN: break
		if spam_space: press_space()
		await process_frame
		if gm.state != seen.back(): seen.append(gm.state)
	return seen

func check_no_turn(label: String) -> void:
	var before := spawned
	await idle()
	check(gm.state == PLAYER_TURN and spawned == before, label)

func _run() -> void:
	Engine.time_scale = 10.0
	var game = load("res://scenes/game.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	# Nodes are not ready until the first frame
	await process_frame
	gm = game.get_node("GameManager")
	card_manager = game.get_node("CardManager")
	enemy_manager = game.get_node("EnemyManager")
	# Round 1 only brings 12 enemies. This test is about the turn loop, so the bag
	# is topped up to keep 3 arriving every turn (round_test.gd covers the bag).
	for i in 60:
		enemy_manager.bag.append(0)
	var spawn_states: Array = []
	enemy_manager.enemies_container.child_entered_tree.connect(func(_enemy):
		spawned += 1
		spawn_states.append(gm.state)
	)

	print("-- opening wave")
	await process_frame
	await follow_turn(true)
	check(gm.state == PLAYER_TURN, "control reaches the player, Space spam during the opening ignored")
	await check_no_turn("no turn advances without input")
	check(spawned == 3, "opening wave appears exactly once (spawned %d)" % spawned)
	check(spawn_states == [SPAWNING, SPAWNING, SPAWNING], "opening wave appears in the spawn phase")

	print("-- one turn")
	var old_enemies: Array = enemy_manager.enemies_in_play.duplicate()
	var old_tiles: Array = old_enemies.map(func(e): return e.current_tile)
	spawn_states.clear()
	press_space()
	var seen := await follow_turn(false)
	check(seen == FULL_CYCLE, "phases run in order Resolve, Enemies, Spawning, PlayerTurn %s" % str(seen))
	check(spawned == 6, "Space adds exactly 3 enemies (total %d)" % spawned)
	check(spawn_states == [SPAWNING, SPAWNING, SPAWNING], "new wave appears after the enemies turn")
	check(old_enemies.map(func(e): return e.current_tile) != old_tiles, "existing enemies moved")
	await check_no_turn("the turn does not repeat by itself")

	print("-- repeated presses")
	press_space()
	press_space()
	seen = await follow_turn(true)
	check(seen == FULL_CYCLE, "Space spam outside PlayerTurn does not skip or repeat phases %s" % str(seen))
	check(spawned == 9, "still exactly 3 more enemies (total %d)" % spawned)
	await check_no_turn("no queued turn afterwards")

	print("-- halo QTE")
	card_manager.is_qte_active = true
	press_space()
	await check_no_turn("Space ignored while is_qte_active")
	card_manager.is_qte_active = false
	card_manager.start_halo_qte(card_manager.player_hand[0])
	await process_frame
	press_space()
	check(not card_manager.is_qte_active, "Space still resolves the QTE gauge")
	await check_no_turn("the Space that resolves the QTE does not end the turn")

	print("-- focused card")
	card_manager.player_hand[0].grab_focus()
	var before := spawned
	press_space()
	seen = await follow_turn(false)
	check(seen == FULL_CYCLE and spawned == before + 3, "Space ends the turn while a card has GUI focus")

	print("-- several turns")
	for turn in 8:
		before = spawned
		press_space()
		seen = await follow_turn(false)
		check(seen == FULL_CYCLE and spawned == before + 3, "turn %d: one cycle, 3 new enemies" % (turn + 1))

	print("%d failure(s)" % failures)
	quit(1 if failures else 0)
