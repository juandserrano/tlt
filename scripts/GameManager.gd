class_name GameManager extends Node

@export_category("Scenes")
@export var enemy_manager: EnemyManager
@export var player: Player
@export var audio_stream_player: AudioStreamPlayer
@export var particle_manager: ParticleManager
@export var card_manager: CardManager

var flying_text_scene = preload("res://scenes/FlyingText.tscn")

const sound_falling_impact = preload("res://resources/sounds/falling_impact.wav")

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

@onready var hud: HUD = get_node("../HUD")
@onready var hex_grid: HexGrid = get_node("../World/HexGrid")
@onready var skill_screen: SkillScreen = get_node("../SkillScreen")

func _on_enemy_attacked_player(_enemy: Enemy, impact_pos: Vector3, damage: int):
	player.damage_player(damage)
	if particle_manager:
		particle_manager.spawn_explosion(impact_pos)
	audio_stream_player.stream = sound_falling_impact
	audio_stream_player.play()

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

# Nothing moves or can be played once the tower has fallen
func end_game() -> void:
	state = GameState.GameOver
	if card_manager:
		card_manager.end_turn()
	hud.show_game_over()

func restart() -> void:
	get_tree().reload_current_scene()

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
	if spawning_wave: return
	spawning_wave = true
	await enemy_manager.spawn_round_wave()
	if state == GameState.PlayerTurn:
		var healed := player.regenerate()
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
	if player.skill_points > 0:
		skill_screen.open()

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
		next_round()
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
