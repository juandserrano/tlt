class_name EnemyManager extends Node

@export var player_tower: Player

@onready var hex_grid = get_node("/root/Game/World/HexGrid")
@onready var card_manager: CardManager = get_node("/root/Game/CardManager")
var enemies_in_play: Array[Enemy]
# The round being played, and the enemies (EnemyClass) still to come
var level: LevelResource
var round_number: int = 1
var bag: Array[int] = []
var opening_wave_pending: bool = false
# Chance each turn that a piece with a laser stops to charge it
var laser_chance: float = 0.3
# H shows every enemy's health; otherwise only the one under the pointer
var show_all_health: bool = false
static var hovered_enemy: Enemy
var enemies_container: Node3D # Container to hold all enemy scene instances
var enemy_scene: PackedScene = preload("res://scenes/enemy.tscn")
var pawn_mesh = preload("res://resources/models/enemies/pawn_mesh.tres")
var knight_mesh = preload("res://resources/models/enemies/knight_mesh.tres")
var bishop_mesh = preload("res://resources/models/enemies/bishop_mesh.tres")
var queen_mesh = preload("res://resources/models/enemies/queen_mesh.tres")
var king_mesh = preload("res://resources/models/enemies/king_mesh.tres")

var flying_text_scene = preload("res://scenes/FlyingText.tscn")


const SPAWN_RADIUS: int = 12
const WAVE_SIZE: int = 3

enum EnemyClass {
	Pawn,
	Knight,
	Bishop,
	Queen,
	King
}

enum EnemyVariant {
	Standard,
	Volatile,
	Enraged,
	Armored
}

func _on_mouse_hover_enemy(enemy: Enemy):
	hovered_enemy = enemy

func _on_mouse_unhover_enemy(_enemy: Enemy):
	hovered_enemy = null

func _on_enemy_died(enemy: Enemy):
	# Remove from EnemyManager's tracking array
	if enemies_in_play.has(enemy):
		enemies_in_play.erase(enemy)
		enemy.shrink_and_free_enemy()
		player_tower.gain_xp(Player.XP_BY_CLASS[enemy.enemy_class])
		if enemy.variant == EnemyVariant.Volatile:
			explode(enemy)

# A volatile takes its neighbors with it, and hurts the tower if it stood next to it
func explode(enemy: Enemy) -> void:
	show_text(enemy.global_position, "BOOM!", Color.ORANGE)
	Audio.play("impact")
	get_tree().call_group("camera", "shake", 0.4)
	enemy.particle_manager.spawn_explosion(enemy.position)
	# Iterate a copy: the blast can set off other volatiles
	for other in enemies_in_play.duplicate():
		if hex_distance(other.current_tile, enemy.current_tile) == 1:
			other.take_damage(VOLATILE_BLAST_DAMAGE)
	if not enemy.exploded_on_tower and hex_distance(enemy.current_tile, player_tower.current_tile) <= TOWER_REACH:
		player_tower.damage_player(VOLATILE_BLAST_DAMAGE)
	
# Empties the board and fills the bag
func setup_round(number: int) -> void:
	for enemy in enemies_in_play:
		enemy.queue_free()
	enemies_in_play.clear()
	round_number = number
	level = LevelResource.for_round(number)
	bag = level.bag()
	bag.shuffle()
	opening_wave_pending = true

# Nothing left on the board nor in the bag
func is_cleared() -> bool:
	return enemies_in_play.is_empty() and bag.is_empty() and not opening_wave_pending

# Takes the next wave out of the bag
func draw_wave() -> Array[int]:
	var wave: Array[int] = []
	if opening_wave_pending:
		opening_wave_pending = false
		for kind in level.opening_wave():
			if bag.has(kind):
				bag.erase(kind)
				wave.append(kind)
	else:
		while wave.size() < WAVE_SIZE and not bag.is_empty():
			wave.append(bag.pop_back())
	return wave

func spawn_round_wave():
	var wave := draw_wave()
	if not wave.is_empty():
		var tween = create_tween()
		for kind in wave:
			tween.tween_callback(spawn_enemy_of_class.bind(kind, roll_variant(kind)))
			tween.tween_interval(0.2)
		await tween.finished
	
	GameManager.state = GameManager.GameState.PlayerTurn

func _on_enemy_hit_ground():
	Audio.play("impact")
	get_tree().call_group("camera", "shake", 0.08)

const ELITE_FIRST_ROUND: int = 4
const ELITE_KINDS = [EnemyVariant.Enraged, EnemyVariant.Armored, EnemyVariant.Volatile]
const VOLATILE_BLAST_DAMAGE: int = 2

# Share of pawns that arrive as elites: 20% on round 4 and 5% more each round
func elite_chance(number: int) -> float:
	if number < ELITE_FIRST_ROUND: return 0.0
	return minf(0.2 + 0.05 * (number - ELITE_FIRST_ROUND), 1.0)

# Only pawns are ever elites, each kind as likely as the others
func roll_variant(enemy_class: EnemyClass) -> EnemyVariant:
	if enemy_class != EnemyClass.Pawn or randf() >= elite_chance(round_number):
		return EnemyVariant.Standard
	return ELITE_KINDS.pick_random()

func spawn_enemy_of_class(enemy_class: EnemyClass, variant: EnemyVariant = EnemyVariant.Standard) -> void:
	var enemy = enemy_scene.instantiate() as Enemy
	enemy.enemy_class = enemy_class
	match enemy.enemy_class:
		EnemyClass.Pawn:
			enemy.res = preload("res://resources/enemies/pawn.tres")
		EnemyClass.Knight:
			enemy.res = preload("res://resources/enemies/knight.tres")
		EnemyClass.Bishop:
			enemy.res = preload("res://resources/enemies/bishop.tres")
		EnemyClass.Queen:
			enemy.res = preload("res://resources/enemies/queen.tres")
		EnemyClass.King:
			enemy.res = preload("res://resources/enemies/king.tres")
	
	enemies_container.add_child(enemy)
	enemy.set_variant(variant)
	var spawn_pos = get_free_spawn_tile()
	enemies_in_play.append(enemy)
	enemy.spawn_above_ground(spawn_pos.x, spawn_pos.y)

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	#Subscribe to signals
	Signals.enemy_died.connect(_on_enemy_died)
	Signals.enemy_hit_ground.connect(_on_enemy_hit_ground)
	Signals.mouse_hover_enemy.connect(_on_mouse_hover_enemy)
	Signals.mouse_unhover_enemy.connect(_on_mouse_unhover_enemy)
	Signals.enemy_damaged.connect(_on_enemy_damaged)


	# Create and add the container for enemy instances
	enemies_container = Node3D.new()
	enemies_container.name = "EnemiesContainer"
	add_child(enemies_container)
	setup_round(1)

# A free tile on the spawn ring, or on the next ring out if that one is full
func get_free_spawn_tile() -> Vector2i:
	for distance in range(SPAWN_RADIUS, hex_grid.grid_radius + 1):
		var tile := get_random_free_hex_at_distance(distance)
		if tile != Vector2i.ZERO:
			return tile
	push_warning("No free tile to spawn on")
	return Vector2i.ZERO

# Get a random hexagonal coordinate at exactly 'distance' tiles from origin (0, 0)
func get_random_free_hex_at_distance(distance: int) -> Vector2i:
	var possible_coords: Array[Vector2i] = []
	
	# Generate all hexes at exactly this distance
	for q in range(-distance, distance + 1):
		for r in range(-distance, distance + 1):
			# Calculate hex distance using axial coordinate formula
			var dist = (abs(q) + abs(r) + abs(q + r)) / 2
			if dist == distance and not is_tile_occupied(q, r):
				possible_coords.append(Vector2i(q, r))
	
	# Pick a random coordinate from the list
	if possible_coords.size() > 0:
		return possible_coords[randi() % possible_coords.size()]
	else:
		return Vector2i.ZERO # the ring is full
	
func is_tile_occupied(q: int, r: int) -> bool:
	for enemy in enemies_in_play:
		if enemy.current_tile == Vector2i(q, r):
			return true
	return false

const TOWER_REACH: int = 2

# Fog hides every enemy standing inside it
func is_hidden(enemy: Enemy) -> bool:
	for fog in get_tree().get_nodes_in_group("fog"):
		if fog.covers(enemy.position):
			return true
	return false

# A dodging knight only moves: nothing may hurt the tower during the player's turn
func knight_evade(knight: Enemy):
	show_text(knight.global_position, "Dodged!", Color.SKY_BLUE)
	Audio.play("dodge")
	var tile = next_step(knight.current_tile, false, false)
	if tile != null:
		knight.move_along([tile] as Array[Vector2i])

func try_to_move_enemy(enemy: Enemy):
	if enemy.is_charging:
		fire_laser(enemy)
		await get_tree().create_timer(0.5, false).timeout
		return
	if enemy.res.laser_damage > 0 and randf() < laser_chance:
		enemy.start_charging()
		show_text(enemy.global_position, "CHARGING!", Color.RED)
		await get_tree().create_timer(0.3, false).timeout
		return
	
	if enemy.shoring_turns > 0:
		keep_shoring(enemy)
		return
	
	#Check if enemy is at striking distance from player
	if hex_distance(enemy.current_tile, player_tower.current_tile) <= TOWER_REACH:
		enemy.melee_attack_player()
		# Spike Walls hurt whoever strikes the tower
		var spikes := player_tower.skill_bonus("spikes")
		if spikes > 0 and enemy.current_health > 0:
			enemy.take_damage(spikes)
		await get_tree().create_timer(0.1, false).timeout
		return
	
	# Up to as many tiles as the piece covers; arriving does not let it attack yet
	var path: Array[Vector2i] = []
	var at := enemy.current_tile
	for step in enemy.moves_per_turn:
		if hex_distance(at, player_tower.current_tile) <= TOWER_REACH:
			break
		# Only the first step may go sideways around a crowd
		var tile = next_step(at, step > 0, true)
		if tile == null:
			break
		if hex_grid.is_moat(tile):
			start_shoring(enemy, tile)
			break
		path.append(tile)
		at = tile
	
	if not path.is_empty():
		enemy.move_along(path)
		await get_tree().create_timer(0.1, false).timeout

# Hits the tower from wherever the piece stands
func fire_laser(enemy: Enemy) -> void:
	enemy.stop_charging()
	Audio.play("laser")
	var impact := player_tower.position + Enemy.LASER_HEIGHT
	var beam := Enemy.make_beam(enemy.position + Enemy.LASER_HEIGHT, impact, 0.25, Color(1, 0.4, 0.3, 0.9))
	add_child(beam)
	var fade := beam.create_tween()
	fade.tween_interval(0.3)
	fade.tween_property(beam, "transparency", 1.0, 0.4)
	fade.tween_callback(beam.queue_free)
	Signals.enemy_attacked_player.emit(enemy, impact, enemy.res.laser_damage)

# Filling in a moat tile costs this turn and the next one
func start_shoring(enemy: Enemy, tile: Vector2i) -> void:
	enemy.shoring_tile = tile
	enemy.shoring_turns = 1
	show_text(enemy.global_position, "Shoring!", Color.LIGHT_GRAY)

func keep_shoring(enemy: Enemy) -> void:
	enemy.shoring_turns -= 1
	show_text(enemy.global_position, "Shoring!", Color.LIGHT_GRAY)
	if enemy.shoring_turns == 0:
		hex_grid.set_tile_as_moat(enemy.shoring_tile, false)
		Audio.play("moat")

# The free neighbor closest to the tower, or null if there is none
func next_step(from: Vector2i, only_closer: bool, may_enter_moat: bool):
	var tower_tile := player_tower.current_tile
	for neighbor in get_neighbors_sorted_by_distance(from, tower_tile):
		# The tiles around the tower belong to the tower
		if hex_distance(neighbor, tower_tile) < TOWER_REACH:
			continue
		if only_closer and hex_distance(neighbor, tower_tile) >= hex_distance(from, tower_tile):
			continue
		if is_tile_occupied(neighbor.x, neighbor.y):
			continue
		if not may_enter_moat and hex_grid.is_moat(neighbor):
			continue
		return neighbor
	return null

func enemies_move_or_attack():
	# Iterate a copy: enemies can die while we are awaiting
	for enemy in enemies_in_play.duplicate():
		if GameManager.state == GameManager.GameState.GameOver: return
		if is_instance_valid(enemy) and enemies_in_play.has(enemy):
			await try_to_move_enemy(enemy)


# Returns all neighboring tiles sorted by distance to target (closest first)
func get_neighbors_sorted_by_distance(from_tile: Vector2i, target_coord: Vector2i) -> Array[Vector2i]:
	# Define the 6 neighbors in axial coordinates for hexagonal grids
	var neighbors: Array[Vector2i] = [
		Vector2i(from_tile.x + 1, from_tile.y), # East
		Vector2i(from_tile.x - 1, from_tile.y), # West
		Vector2i(from_tile.x, from_tile.y + 1), # Southeast
		Vector2i(from_tile.x, from_tile.y - 1), # Northwest
		Vector2i(from_tile.x + 1, from_tile.y - 1), # Northeast
		Vector2i(from_tile.x - 1, from_tile.y + 1) # Southwest
	]
	
	# Create array of [neighbor, distance] pairs
	var neighbor_distances: Array = []
	for neighbor in neighbors:
		var distance = hex_distance(neighbor, target_coord)
		neighbor_distances.append({"tile": neighbor, "distance": distance})
	
	# Sort by distance (ascending)
	neighbor_distances.sort_custom(func(a, b): return a["distance"] < b["distance"])
	
	# Extract just the tiles in sorted order
	var sorted_neighbors: Array[Vector2i] = []
	for item in neighbor_distances:
		sorted_neighbors.append(item["tile"])
	
	return sorted_neighbors

# Calculate hexagonal distance between two axial coordinates
func hex_distance(a: Vector2i, b: Vector2i) -> int:
	return (abs(a.x - b.x) + abs(a.x + a.y - b.x - b.y) + abs(a.y - b.y)) / 2

func _on_enemy_damaged(enemy: Enemy, amount: int):
	show_text(enemy.global_position, String.num(amount, 0), Color.DARK_ORANGE)

# Text that pops out of a point of the board and fades away
func _unhandled_key_input(event: InputEvent) -> void:
	if event.pressed and not event.echo and event.keycode == KEY_H:
		show_all_health = not show_all_health
		get_viewport().set_input_as_handled()

# What fog hides shows nothing
func _process(_delta: float) -> void:
	var under: Array = card_manager.get_enemies_at(card_manager.hover_position)
	var pointed = under[0] if not under.is_empty() else null
	for enemy in enemies_in_play:
		enemy.show_health((show_all_health or enemy == pointed) and not is_hidden(enemy))

func show_text(at: Vector3, message: String, color: Color):
	var text: Label3D = flying_text_scene.instantiate()
	add_child(text)
	text.show()
	text.global_position = at
	text.text = message
	text.transparency = 1
	text.modulate = color

	# Random horizontal direction
	var random_x = randf_range(-2.0, 2.0)
	var random_z = randf_range(-1.0, 1.0)
	var target_pos = text.global_position + Vector3(random_x, 4, random_z)
	
	var tween1 = create_tween()
	tween1.tween_property(text, "transparency", 0, 0.5)
	tween1.tween_property(text, "transparency", 0, 0.5)
	tween1.tween_property(text, "transparency", 1, 0.5)

	var tween2 = create_tween()
	tween2.set_ease(Tween.EASE_OUT) # Creates arc effect
	tween2.set_trans(Tween.TRANS_QUAD) # Parabolic motion
	tween2.tween_property(text, "position", target_pos, 1.5)
	tween2.tween_callback(text.queue_free)
