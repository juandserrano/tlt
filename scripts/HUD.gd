class_name HUD extends Control

const MESSAGE_SECONDS: float = 2.0

@onready var message_label: Label = $Message

var message_tween: Tween

# Short explanation shown at the top of the screen
func show_message(text: String) -> void:
	message_label.text = text
	message_label.modulate.a = 1.0
	if message_tween:
		message_tween.kill()
	message_tween = create_tween()
	message_tween.tween_interval(MESSAGE_SECONDS)
	message_tween.tween_property(message_label, "modulate:a", 0.0, 0.3)
