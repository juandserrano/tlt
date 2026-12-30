extends Area3D

var target: Node3D # Can be Enemy
var damage: int
var speed: float = 25.0
@onready var enemy_manager: EnemyManager = $"/root/Game/EnemyManager"

func _ready() -> void:
	add_to_group("projectiles")

func launch(enemy: Enemy, amount: int) -> void:
	target = enemy
	damage = amount
	enemy.incoming_hits.append(amount)

func _process(delta: float) -> void:
	if not is_instance_valid(target):
		queue_free()
		return
	
	var target_pos = target.global_position
	# Aim for the center/body
	target_pos.y += 0.5
	
	var direction = (target_pos - global_position).normalized()
	var distance = global_position.distance_to(target_pos)
	
	# Look at the target
	look_at(target_pos)
	
	# A long frame must not carry the arrow past its target
	if distance < maxf(0.5, speed * delta):
		_hit(target)
		queue_free()
		return

	global_position += direction * speed * delta

func _hit(enemy: Enemy) -> void:
	enemy.incoming_hits.erase(damage)
	get_tree().call_group("camera", "shake", 0.06)
	if enemy.enemy_class == EnemyManager.EnemyClass.Knight and randf() < enemy.evade_probability:
		enemy_manager.knight_evade(enemy)
	else:
		enemy.take_damage(damage)
