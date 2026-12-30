extends Node

# The mace cursor. Autoload "Cursor".

# The middle of the mace's head is what clicks
const HOTSPOT = Vector2(12, 12)

# Loaded and let go by hand: a texture still held at shutdown is reported as a leak
var up: Texture2D
var down: Texture2D

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	up = load("res://resources/textures/cursor/cursor1.png")
	down = load("res://resources/textures/cursor/cursor2.png")
	_show(up)

func _exit_tree() -> void:
	Input.set_custom_mouse_cursor(null)
	up = null
	down = null

func _show(texture: Texture2D) -> void:
	Input.set_custom_mouse_cursor(texture, Input.CURSOR_ARROW, HOTSPOT)

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_show(down if event.pressed else up)
