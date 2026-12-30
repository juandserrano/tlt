class_name HUD extends Control

signal discard_pile_pressed
signal restart_pressed

const MESSAGE_SECONDS: float = 2.0

@onready var message_label: Label = $Message

@onready var actions_label: Label = $Actions
@onready var deck_label: Label = $DeckPile/Label
@onready var discard_button: Button = $DiscardPile
@onready var end_turn_hint: Label = $EndTurnHint
@onready var health_label: Label = $Health
@onready var game_over_screen: Control = $GameOver
@onready var restart_button: Button = $GameOver/Restart
@onready var round_label: Label = $Round
@onready var round_complete_screen: Control = $RoundComplete
@onready var xp_bar: ProgressBar = $XP/Bar
@onready var xp_label: Label = $XP/Label
@onready var points_label: Label = $SkillPoints

var message_tween: Tween
# Times the discard pile has been shuffled back into the deck
var reshuffles: int = 0

func _ready() -> void:
	discard_button.pressed.connect(func(): discard_pile_pressed.emit())
	restart_button.pressed.connect(func(): restart_pressed.emit())

func set_health(current: int, maximum: int) -> void:
	health_label.text = "Tower health: %d/%d" % [current, maximum]
	health_label.modulate = Color.WHITE if current > maximum / 4.0 else Color(1, 0.4, 0.4)

# The bar covers the stretch between the current level and the next one
func set_xp(level: int, xp: int) -> void:
	if level >= Player.MAX_LEVEL:
		xp_bar.max_value = 1
		xp_bar.value = 1
		xp_label.text = "Level %d (max)" % level
		return
	var from := Player.xp_for_level(level)
	var to := Player.xp_for_level(level + 1)
	xp_bar.max_value = to - from
	xp_bar.value = xp - from
	xp_label.text = "Level %d - XP %d/%d" % [level, xp, to]

func set_skill_points(points: int) -> void:
	points_label.visible = points > 0
	points_label.text = "Skill Points Available: %d (Press K)" % points
	points_label.modulate.a = 0.75 + 0.25 * sin(Time.get_ticks_msec() * 0.005)

# Where the draw pile is on screen, for cards to come out of
func deck_position() -> Vector2:
	return $DeckPile.get_global_rect().position

# A few card backs cross from the discard pile to the deck
func show_reshuffle() -> void:
	reshuffles += 1
	var from: Vector2 = discard_button.get_global_rect().position
	for i in 5:
		var back := Panel.new()
		back.mouse_filter = Control.MOUSE_FILTER_IGNORE
		back.add_theme_stylebox_override("panel", $DeckPile.get_theme_stylebox("panel"))
		back.size = $DeckPile.size
		back.position = from
		back.visible = false
		add_child(back)
		var tween := back.create_tween()
		tween.tween_interval(0.07 * i)
		tween.tween_callback(back.show)
		tween.tween_property(back, "position", deck_position(), 0.35).set_trans(Tween.TRANS_SINE)
		tween.tween_callback(back.queue_free)

func set_round(number: int, enemies_to_come: int) -> void:
	round_label.text = "Round %d - Enemies to come: %d" % [number, enemies_to_come]

func show_round_complete() -> void:
	message_label.text = ""
	round_complete_screen.visible = true

func hide_round_complete() -> void:
	round_complete_screen.visible = false

func show_game_over() -> void:
	message_label.text = ""
	game_over_screen.visible = true

func set_turn_info(actions_left: int, max_actions: int, deck_size: int, discard_size: int, player_turn: bool) -> void:
	actions_label.text = "Actions: %d/%d" % [actions_left, max_actions]
	actions_label.modulate = Color.WHITE if actions_left > 0 else Color(1, 0.4, 0.4)
	deck_label.text = "Deck\n%d" % deck_size
	discard_button.text = "Discard\n%d" % discard_size
	end_turn_hint.visible = player_turn

# Short explanation shown at the top of the screen
func show_message(text: String) -> void:
	message_label.text = text
	message_label.modulate.a = 1.0
	if message_tween:
		message_tween.kill()
	message_tween = create_tween()
	message_tween.tween_interval(MESSAGE_SECONDS)
	message_tween.tween_property(message_label, "modulate:a", 0.0, 0.3)
