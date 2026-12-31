extends Node3D

var damage: int = 0
var max_radius: float = 30.0 # Approximate hex grid extent
var fade_radius: float = 20.0
var expansion_speed: float = 15.0
var current_radius: float = 1.0

@onready var mesh_instance = $MeshInstance3D
@onready var enemy_manager: EnemyManager = $"/root/Game/EnemyManager"

# Enemies the wave has already reached
var hit: Array[Enemy] = []

func _ready():
	add_to_group("projectiles")
	
	# Create a unique material for fading and radius control
	if mesh_instance and mesh_instance.mesh:
		var mat = mesh_instance.mesh.material
		if mat:
			mesh_instance.material_override = mat.duplicate()
	
	# Set Mesh to maximum size (so shader can draw up to max_radius)
	# PlaneMesh size is (2,2) -> radius 1 in model space.
	# We want model radius to be max_radius.
	mesh_instance.scale = Vector3(max_radius, 1.0, max_radius)

func _process(delta):
	# Expansion
	if current_radius < max_radius:
		current_radius += expansion_speed * delta
		
		# Update Shader Radius (Normalized 0..1 relative to max_radius)
		# We subtract a bit to keep it inside the mesh bounds
		var normalized_radius = (current_radius / max_radius) * 0.9
		var normalized_thickness = 0.2 / max_radius # Thinner ring (was 0.5)
		
		# User wanted edge radius smaller (thinner), so small thickness
		
		var mat = mesh_instance.material_override
		if mat:
			mat.set_shader_parameter("radius", normalized_radius)
			mat.set_shader_parameter("thickness", normalized_thickness)
		
		_damage_reached_enemies()
		
	if current_radius > fade_radius:
		# Fade out and destroy
		_fade_and_destroy(delta)

# Each enemy inside the wave is damaged once
func _damage_reached_enemies() -> void:
	# Iterate a copy: enemies that die leave the list
	for enemy in enemy_manager.enemies_in_play.duplicate():
		if hit.has(enemy): continue
		if Vector2(enemy.position.x - position.x, enemy.position.z - position.z).length() <= current_radius:
			hit.append(enemy)
			enemy.take_damage(damage)

func _fade_and_destroy(delta):
	var mat = mesh_instance.material_override
	if mat is ShaderMaterial:
		var current_dissolve = mat.get_shader_parameter("dissolve")
		current_dissolve += delta * 1.5 # Fade speed
		mat.set_shader_parameter("dissolve", current_dissolve)
		
		if current_dissolve >= 1.0:
			queue_free()
	else:
		# Fallback
		queue_free()
