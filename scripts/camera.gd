extends Camera3D

# WASD moves it, the wheel zooms, and it shakes when something hits hard.

const FOV_CLOSE: float = 45.0
const FOV_FAR: float = 80.0
const FOV_STEP: float = 5.0

var camera_speed: float = 10
var fov_target: float
# Sideways offset of the view, used to leave one map and arrive at the next
var slide: float = 0.0
var shake_strength: float = 0.0

func _ready() -> void:
	add_to_group("camera")
	fov_target = fov

func shake(strength: float) -> void:
	shake_strength = maxf(shake_strength, strength)

func _process(delta: float) -> void:
	if Input.is_action_pressed("camera_forward"):
		position.z -= camera_speed * delta
	if Input.is_action_pressed("camera_backwards"):
		position.z += camera_speed * delta
	if Input.is_action_pressed("camera_left"):
		position.x -= camera_speed * delta
	if Input.is_action_pressed("camera_right"):
		position.x += camera_speed * delta
	fov = move_toward(fov, fov_target, 60.0 * delta)
	shake_strength = move_toward(shake_strength, 0.0, 1.5 * delta)
	h_offset = slide + randf_range(-1.0, 1.0) * shake_strength
	v_offset = randf_range(-1.0, 1.0) * shake_strength

# Unhandled, so the wheel over a screen on top of the board does not reach it
func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventMouseButton or not event.pressed: return
	if event.button_index == MOUSE_BUTTON_WHEEL_UP:
		fov_target = maxf(fov_target - FOV_STEP, FOV_CLOSE)
	elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		fov_target = minf(fov_target + FOV_STEP, FOV_FAR)
