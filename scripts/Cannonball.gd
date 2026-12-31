extends Area3D

var target_pos: Vector3
var damage: int
var radius: int
var speed: float = 15.0

var final_target_pos: Vector3

const TOWER_SPLASH_DAMAGE: int = 1

func _ready() -> void:
	add_to_group("projectiles")

func _process(delta: float) -> void:
	final_target_pos = target_pos
	
	var direction = (final_target_pos - global_position).normalized()
	var distance = global_position.distance_to(final_target_pos)
	
	# A long frame must not carry the ball past its target
	if distance < maxf(0.5, speed * delta):
		_explode_and_damage()
		queue_free()
		return

	global_position += direction * speed * delta

func _explode_and_damage():
	var particle_manager = get_node("/root/Game/ParticleManager")
	if particle_manager:
		particle_manager.spawn_explosion(final_target_pos)
	get_tree().call_group("camera", "shake", 0.5)

	var hex_grid = get_node("/root/Game/World/HexGrid")
	var enemy_manager = get_node("/root/Game/EnemyManager")
	var player_tower = get_node("/root/Game/PlayerTower")

	var affected_tiles = hex_grid.tiles_in_radius(hex_grid.world_to_axial(final_target_pos), radius)
	
	# Iterate a copy: enemies that die leave the list
	for enemy in enemy_manager.enemies_in_play.duplicate():
		if enemy.current_tile in affected_tiles:
			enemy.take_damage(damage)
	
	# Firing on your own doorstep hurts
	if player_tower.current_tile in affected_tiles:
		player_tower.damage_player(TOWER_SPLASH_DAMAGE)
