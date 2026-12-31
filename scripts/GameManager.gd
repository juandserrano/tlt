class_name GameManager extends Node

@export_category("Scenes")
@export var enemy_manager: EnemyManager
@export var player: Player
@export var particle_manager: ParticleManager
@export var card_manager: CardManager

var flying_text_scene = preload("res://scenes/FlyingText.tscn")

enum GameState {
  MainMenu,
  Spawning,
  PlayerTurn,
  Resolve,
  EnemiesTurn,
  Paused,
  GameOver,
  RoundWon
}

static var state: GameState
var round_number: int = 1
var processing_enemies: bool = false
var spawning_wave: bool = false
# The slide from a won round to the next one
var transitioning: bool = false
# What a save made during the round holds: nothing won or spent in it is kept
var round_start: Dictionary = {}
const TOWER_LIFT: float = 30.0
const SLIDE: float = 50.0
const TRANSITION_STEP: float = 0.4

@onready var hud: HUD = get_node("../HUD")
@onready var hex_grid: HexGrid = get_node("../World/HexGrid")
@onready var skill_screen: SkillScreen = get_node("../SkillScreen")

func _on_enemy_attacked_player(_enemy: Enemy, impact_pos: Vector3, damage: int):
	player.damage_player(damage)
	if particle_manager:
		particle_manager.spawn_explosion(impact_pos)
	Audio.play("impact")

func _ready() -> void:
	if not particle_manager:
		particle_manager = get_tree().current_scene.find_child("ParticleManager")
	
	if not card_manager:
		card_manager = get_tree().current_scene.find_child("CardManager", true, false)

	Signals.enemy_attacked_player.connect(_on_enemy_attacked_player)
	Signals.player_damaged.connect(_on_player_damaged)
	state = GameState.Spawning
	hud.restart_pressed.connect(restart)
	player.leveled_up.connect(func(level): hud.show_message("Level %d! +1 skill point" % level))
	# The other nodes set themselves up first; a loaded save goes on top
	get_parent().ready.connect(_apply_pending_save, CONNECT_ONE_SHOT)
	player.skills_changed.connect(_on_skills_changed)

# Nothing moves or can be played once the tower has fallen
func end_game() -> void:
	state = GameState.GameOver
	if card_manager:
		card_manager.end_turn()
	if SaveGame.slot != "":
		hud.restart_button.text = "Retry round"
	hud.show_game_over()

# With a save slot, the round is retried from its last save
func restart() -> void:
	if SaveGame.slot != "":
		var entry := SaveGame.read(SaveGame.slot)
		if entry.has("error"):
			hud.show_message(entry.error)
			return
		SaveGame.pending = entry.data
	get_tree().paused = false
	get_tree().reload_current_scene()

func _apply_pending_save() -> void:
	var data := SaveGame.pending
	if data.is_empty(): return
	SaveGame.pending = {}
	round_number = int(data.round)
	player.skills.assign(data.skills)
	player.level = int(data.level)
	player.xp_hundredths = int(data.xp_hundredths)
	player.skill_points = int(data.skill_points)
	player.refresh_skill_stats()
	player.current_health = mini(int(data.health), player.max_health)
	enemy_manager.setup_round(round_number)
	card_manager.setup_round(enemy_manager.level.deck)
	mark_round_start()

func mark_round_start() -> void:
	round_start = save_data(round_number, player.current_health)

# Skills bought or refunded between rounds are saved at once
func _on_skills_changed() -> void:
	if state == GameState.RoundWon:
		autosave()

func save_data(at_round: int, health: int) -> Dictionary:
	return {
		"round": at_round,
		"health": health,
		"xp_hundredths": player.xp_hundredths,
		"level": player.level,
		"skill_points": player.skill_points,
		"skills": player.skills.duplicate(),
	}

# Between rounds the save already points at the next one, with what was won.
# During a round it goes back to how the round started.
func _write_save() -> bool:
	var data := round_start
	if state == GameState.RoundWon:
		data = save_data(round_number + 1, player.max_health)
	return SaveGame.write(SaveGame.slot, data)

# Saving asked for by the player. Returns what to say.
func save_now() -> String:
	if SaveGame.slot == "":
		return "No save slot: start a game from the menu"
	if state == GameState.GameOver:
		return "The tower has fallen: nothing to save"
	if not _write_save():
		return "Could not save the game"
	if state == GameState.RoundWon:
		return "Game saved - loading starts the next round"
	return "Game saved - loading returns to the start of this round"

func autosave() -> void:
	if SaveGame.slot == "" or state == GameState.GameOver: return
	if not _write_save():
		hud.show_message("Could not save the game")

func _process(_delta: float) -> void:
	hud.set_health(player.current_health, player.max_health)
	hud.set_xp(player.level, player.xp())
	hud.set_skill_points(player.skill_points)
	hud.set_round(round_number, enemy_manager.bag.size())
	match state:
		GameState.Spawning:
			do_spawn_phase()
		GameState.PlayerTurn:
			do_player_turn()
		GameState.Resolve:
			do_resolve_phase()
		GameState.EnemiesTurn:
			do_enemies_turn()

func do_spawn_phase():
	# Called every frame while Spawning, and the wave takes several frames
	if spawning_wave or transitioning: return
	spawning_wave = true
	# No repairs on a round's first turn, so reloading a save cannot heal
	var opening := enemy_manager.opening_wave_pending
	await enemy_manager.spawn_round_wave()
	if state == GameState.PlayerTurn:
		var healed := 0 if opening else player.regenerate()
		if healed > 0:
			enemy_manager.show_text(player.global_position + Vector3(0, 3, 0), "+%d" % healed, Color.PALE_GREEN)
		card_manager.start_player_turn()
	spawning_wave = false

func do_player_turn():
	if card_manager and card_manager.is_qte_active: return
	# A shot still travelling finishes first
	if enemy_manager.is_cleared() and get_tree().get_nodes_in_group("projectiles").is_empty():
		win_round()

func win_round() -> void:
	state = GameState.RoundWon
	card_manager.end_turn()
	hud.show_round_complete()
	autosave()
	if player.skill_points > 0:
		skill_screen.open()

# The tower lifts off, the view slides to the new map and the tower drops on it
func advance_round() -> void:
	if transitioning or state != GameState.RoundWon: return
	transitioning = true
	hud.hide_round_complete()
	var camera = get_node("../Camera3D")
	var home := player.position
	await _transition_step(func(y): player.position.y = y, home.y, home.y + TOWER_LIFT)
	# The tower travels with the view, so it stays in the middle of the screen
	var travel := func(x):
		camera.slide = x
		player.position.x = home.x + x
	await _transition_step(travel, 0.0, SLIDE)
	next_round()
	await _transition_step(travel, -SLIDE, 0.0)
	await _transition_step(func(y): player.position.y = y, home.y + TOWER_LIFT, home.y)
	player.position = home
	camera.shake(0.4)
	particle_manager.spawn_explosion(home)
	Audio.play("impact")
	transitioning = false

func _transition_step(apply: Callable, from: float, to: float) -> void:
	var tween := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.tween_method(apply, from, to, TRANSITION_STEP)
	await tween.finished

# New map, deck and enemies; the tower is repaired
func next_round() -> void:
	round_number += 1
	hud.hide_round_complete()
	get_tree().call_group("fog", "queue_free")
	get_tree().call_group("projectiles", "queue_free")
	hex_grid.new_map()
	enemy_manager.setup_round(round_number)
	card_manager.setup_round(enemy_manager.level.deck)
	player.current_health = player.max_health
	state = GameState.Spawning
	mark_round_start()
	autosave()

# Uses _input because a clicked card keeps GUI focus and would consume Space
func _input(event: InputEvent) -> void:
	if not event.is_action_pressed("next turn"): return
	# Leave the event for the QTE gauge, which also listens for Space
	if card_manager and card_manager.is_qte_active: return
	if state == GameState.PlayerTurn:
		card_manager.end_turn()
		state = GameState.Resolve
		get_viewport().set_input_as_handled()
	elif state == GameState.RoundWon:
		advance_round()
		get_viewport().set_input_as_handled()

func do_enemies_turn():
	if processing_enemies: return
	processing_enemies = true
	await enemy_manager.enemies_move_or_attack()
	if state != GameState.GameOver:
		state = GameState.Spawning
	processing_enemies = false

func do_resolve_phase() -> void:
	# Let arrows and other shots land before anything else moves
	if not get_tree().get_nodes_in_group("projectiles").is_empty(): return
	
	# Existing fog ages before this turn's fog appears
	get_tree().call_group("fog", "advance_turn")
	
	# Handle autoplay cards (like fog)
	if card_manager:
		# Iterate backwards so we can safely remove cards while iterating
		for i in range(card_manager.player_hand.size() - 1, -1, -1):
			var card = card_manager.player_hand[i]
			if card.card_resource.is_autoplay:
				if card.card_type == CardManager.CardType.Fog:
					# Call the new_fog_cloud function
					card.card_resource.new_fog_cloud()
					card_manager.destroy_card_after_use(card)
	
	state = GameState.EnemiesTurn


func _on_player_damaged(player: Player, damage: int):
	get_tree().call_group("camera", "shake", 0.25)
	if player.current_health <= 0 and state != GameState.GameOver:
		end_game()
	var text: Label3D = flying_text_scene.instantiate()
	add_child(text)
	text.show()
	text.global_position = player.global_position
	text.text = String.num(damage, 0)
	text.transparency = 1
	text.modulate = Color.INDIAN_RED

	# Random horizontal direction
	var random_x = randf_range(-2.0, 2.0)
	var random_z = randf_range(-1.0, 1.0)
	var target_pos = text.global_position + Vector3(random_x, 4, random_z)
	
	var tween1 = create_tween()
	tween1.tween_property(text, "transparency", 0, 0.5)
	tween1.tween_property(text, "transparency", 0, 0.5)
	tween1.tween_property(text, "transparency", 1, 0.5)

	var tween2 = create_tween()
	tween2.set_ease(Tween.EASE_OUT) # Creates arc effect
	tween2.set_trans(Tween.TRANS_QUAD) # Parabolic motion
	tween2.tween_property(text, "position", target_pos, 1.5)
	tween2.tween_callback(text.queue_free)
