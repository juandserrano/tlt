class_name EnemyResource extends Resource 

@export var max_health: int
@export var mesh: Mesh
@export var moves_per_turn: int
@export var attack_damage: int = 1
# Above 0 the piece can stop to charge a laser that hits from anywhere
@export var laser_damage: int = 0
@export_range(0, 1, 0.01) var evade_probability: float 

