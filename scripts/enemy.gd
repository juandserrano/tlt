class_name Enemy
extends Node3D

@export var res: EnemyResource
var max_health: int
var moves_per_turn: int
var attack_damage: int
# Turns still to spend filling in the moat tile ahead
var shoring_turns: int = 0
var shoring_tile: Vector2i
var move_tween: Tween
# Charging the laser: it fires on the enemy's next turn
var is_charging: bool = false
var charge_beam: MeshInstance3D
var current_health: int
var evade_probability: float
# Hits already on their way (arrows in flight), one entry each
var incoming_hits: Array[int] = []

# Elite pawns: set with set_variant once the enemy is in the scene
var variant: EnemyManager.EnemyVariant = EnemyManager.EnemyVariant.Standard
var armor: int = 0 # whole hits the piece still ignores
var variant_ring: MeshInstance3D
# A volatile that blew up against the tower has already done its damage there
var exploded_on_tower: bool = false

enum Marker { NONE, VALID, HOVERED }
var marker: Marker = Marker.NONE
var marker_mesh: MeshInstance3D
# Shown with H or while the pointer is over the piece
var health_label: Label3D


const SPAWN_HEIGHT: int = 10

@onready var grid: HexGrid = $"/root/Game/World/HexGrid"
@onready var particle_manager: ParticleManager = $"/root/Game/ParticleManager"
@onready var enemy_manager: EnemyManager = $"/root/Game/EnemyManager"

# Tile-based position tracking
var current_tile: Vector2i # Stores the axial coordinates (q, r)
var enemy_class: EnemyManager.EnemyClass

# Click detection
var is_mouse_over: bool = false
var has_hit_ground: bool = false # Track if enemy has landed

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	$"MeshInstance3D".mesh = res.mesh
	setup_collision_box()
	max_health = res.max_health
	current_health = max_health
	evade_probability = res.evade_probability
	moves_per_turn = res.moves_per_turn
	attack_damage = res.attack_damage
	# Set up input handling
	set_process_input(true)

func setup_collision_box():
	# Update collision shape to match the mesh dimensions
	var aabb = $"MeshInstance3D".mesh.get_aabb()
	
	# Create new box shape matching mesh dimensions
	var new_shape = BoxShape3D.new()
	new_shape.size = aabb.size
	
	# Update the collision shape
	$CollisionShape3D.shape = new_shape
	
	# Center the collision shape on the mesh
	$CollisionShape3D.position = aabb.get_center()
	
func show_health(shown: bool) -> void:
	if not shown:
		if health_label: health_label.visible = false
		return
	if not health_label:
		health_label = Label3D.new()
		health_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		health_label.no_depth_test = true
		health_label.font_size = 64
		health_label.outline_size = 16
		health_label.pixel_size = 0.01
		health_label.position.y = $"MeshInstance3D".mesh.get_aabb().end.y + 0.4
		add_child(health_label)
	health_label.text = "%d/%d" % [current_health, max_health]
	if armor > 0:
		health_label.text += " +armor"
	health_label.visible = true

# Walks tile by tile; the enemy counts as being on the last one at once
func move_along(path: Array[Vector2i]):
	current_tile = path.back()
	Audio.play("move")
	if move_tween:
		move_tween.kill()
	move_tween = create_tween()
	move_tween.set_ease(Tween.EASE_IN_OUT)
	move_tween.set_trans(Tween.TRANS_CUBIC)
	var seconds := 0.3 if path.size() == 1 else 0.2
	for tile in path:
		move_tween.tween_property(self, "position", grid.axial_to_world(tile.x, tile.y), seconds)

	
func spawn_above_ground(q: int, r: int):
	# Set position without animation (for spawning)
	current_tile = Vector2i(q, r)
	position = grid.axial_to_world(q, r)
	position.y = SPAWN_HEIGHT
	fall_after_spawn()


func fall_after_spawn():
	var target_pos = Vector3(position.x, 0, position.z) # Keep X and Z, set Y to 0
	
	var total_duration = 0.5
	var impact_time = total_duration * 0.4 # Approximate first impact time
	
	# Create the bounce tween
	var tween = create_tween()
	tween.set_ease(Tween.EASE_OUT)
	tween.set_trans(Tween.TRANS_BOUNCE)
	tween.tween_property(self, "position", target_pos, total_duration)
	
	# Schedule the impact sound to play at first contact
	get_tree().create_timer(impact_time, false).timeout.connect(func():
		if not has_hit_ground:
			has_hit_ground = true
			Signals.enemy_hit_ground.emit()
	)

func shrink_and_free_enemy():
	stop_charging()
	# Shrink and delete
	var tween = create_tween()
	tween.tween_property(self, "scale", Vector3(0.001, 0.001, 0.001), 0.2)
	tween.tween_callback(func():
		particle_manager.spawn_explosion(position)
		)
	tween.tween_callback(queue_free)

func _on_area_3d_mouse_entered() -> void:
	is_mouse_over = true
	Signals.mouse_hover_enemy.emit(self)

func _on_area_3d_mouse_exited() -> void:
	is_mouse_over = false
	Signals.mouse_unhover_enemy.emit(self)

func melee_attack_player():
	var starting_pos = position
	# Target 20% of the way to (0,0,0)
	var target_pos = position.lerp(Vector3.ZERO, 0.2) # 20% of the way there
	
	var tween = create_tween()
	tween.tween_property(self, "position", target_pos, 0.1)
	if variant == EnemyManager.EnemyVariant.Volatile:
		exploded_on_tower = true
		Signals.enemy_attacked_player.emit(self, target_pos, VOLATILE_ATTACK_DAMAGE)
		die()
		return
	Signals.enemy_attacked_player.emit(self, target_pos, attack_damage)
	tween.tween_property(self, "position", starting_pos, 0.1)

func take_damage(amount: int):
	if current_health <= 0: return
	if armor > 0:
		armor -= 1
		Audio.play("armor")
		enemy_manager.show_text(global_position, "BLOCKED", Color.DEEP_SKY_BLUE)
		_fade_variant_ring()
		return
	Signals.enemy_damaged.emit(self, amount)
	current_health -= amount
	if current_health <= 0:
		die()

func die() -> void:
	current_health = 0
	Signals.enemy_died.emit(self)

# Will the hits in the air be enough to kill it?
func is_doomed() -> bool:
	var damage := 0
	for i in range(armor, incoming_hits.size()):
		damage += incoming_hits[i]
	return current_health - damage <= 0

const VOLATILE_ATTACK_DAMAGE: int = 5
const VARIANT_COLORS = {
	EnemyManager.EnemyVariant.Enraged: Color(1.0, 0.85, 0.0),
	EnemyManager.EnemyVariant.Armored: Color(0.1, 0.45, 1.0),
	EnemyManager.EnemyVariant.Volatile: Color(1.0, 0.1, 0.05),
}

func set_variant(value: EnemyManager.EnemyVariant) -> void:
	variant = value
	if variant == EnemyManager.EnemyVariant.Standard: return
	if variant == EnemyManager.EnemyVariant.Enraged:
		moves_per_turn += 1
	elif variant == EnemyManager.EnemyVariant.Armored:
		armor = 1
	# Inside the target marker, so both can be seen at once
	variant_ring = _make_ring(0.34, 0.48, VARIANT_COLORS[variant])
	variant_ring.position.y = 0.1
	add_child(variant_ring)

func _fade_variant_ring() -> void:
	if variant_ring == null: return
	var tween := variant_ring.create_tween()
	tween.tween_property(variant_ring, "transparency", 1.0, 0.5)
	tween.tween_callback(variant_ring.queue_free)
	variant_ring = null

func _make_ring(inner: float, outer: float, color: Color) -> MeshInstance3D:
	var torus := TorusMesh.new()
	torus.inner_radius = inner
	torus.outer_radius = outer
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	torus.material = material
	var ring := MeshInstance3D.new()
	ring.mesh = torus
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return ring

# Ring on the ground showing that the selected card can hit this enemy
func set_marker(value: Marker) -> void:
	if value == marker: return
	marker = value
	if marker_mesh == null:
		marker_mesh = _make_ring(0.52, 0.62, Color.WHITE)
		marker_mesh.position.y = 0.15
		add_child(marker_mesh)
	marker_mesh.visible = marker != Marker.NONE
	marker_mesh.scale = Vector3.ONE * (1.25 if marker == Marker.HOVERED else 1.0)

# Where the laser leaves the piece and where it lands, in board coordinates
const LASER_HEIGHT := Vector3(0, 1.2, 0)

func start_charging() -> void:
	is_charging = true
	Audio.play("charge")
	# A thin pulsing line warns of the shot
	charge_beam = make_beam(position + LASER_HEIGHT, LASER_HEIGHT, 0.04, Color(1, 0.15, 0.1, 0.7))
	charge_beam.top_level = true # its transform is in board coordinates
	add_child(charge_beam)
	var pulse := charge_beam.create_tween().set_loops()
	pulse.tween_property(charge_beam, "transparency", 0.7, 0.4)
	pulse.tween_property(charge_beam, "transparency", 0.0, 0.4)

func stop_charging() -> void:
	is_charging = false
	if charge_beam:
		charge_beam.queue_free()
		charge_beam = null

static func make_beam(from: Vector3, to: Vector3, width: float, color: Color) -> MeshInstance3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = color
	var mesh := BoxMesh.new()
	mesh.size = Vector3(width, width, from.distance_to(to))
	mesh.material = material
	var beam := MeshInstance3D.new()
	beam.mesh = mesh
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.transform = Transform3D(Basis.looking_at(to - from), (from + to) / 2.0)
	return beam
