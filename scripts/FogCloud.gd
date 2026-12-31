extends Node3D

# Player turns the cloud stays for
const DURATION_TURNS: int = 2
# Enemies closer than this to the centre (on the ground) cannot be targeted
const RADIUS: float = 4.5

@export var fog_duration : float = 1

@onready var fog_volume = $FogVolume

var turns_left: int = DURATION_TURNS

func _ready():
	add_to_group("fog")
	# Each cloud fades on its own
	fog_volume.material = fog_volume.material.duplicate()

func covers(point: Vector3) -> bool:
	return Vector2(point.x - global_position.x, point.z - global_position.z).length() <= RADIUS

# Called once at the end of every player turn
func advance_turn() -> void:
	turns_left -= 1
	if turns_left <= 0:
		dissipate()

func dissipate() -> void:
	remove_from_group("fog")
	var tween = create_tween()
	tween.tween_property(fog_volume.material, "density", 0, fog_duration)
	tween.tween_callback(queue_free)
