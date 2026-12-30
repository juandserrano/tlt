class_name HUD extends Control

signal discard_pile_pressed

const MESSAGE_SECONDS: float = 2.0

@onready var message_label: Label = $Message

@onready var actions_label: Label = $Actions
@onready var deck_label: Label = $DeckPile/Label
@onready var discard_button: Button = $DiscardPile
@onready var end_turn_hint: Label = $EndTurnHint

var message_tween: Tween

func _ready() -> void:
	discard_button.pressed.connect(func(): discard_pile_pressed.emit())

func set_turn_info(actions_left: int, deck_size: int, discard_size: int, player_turn: bool) -> void:
	actions_label.text = "Actions: %d/%d" % [actions_left, CardManager.MAX_ACTIONS]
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
