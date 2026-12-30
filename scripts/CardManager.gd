class_name CardManager extends Node

enum CardType {
	Pawn,
	Knight,
	Bishop,
	King,
	Queen,
	Halo,
	Moat,
	Cannonball,
	Landmines,
	Fog
}

var card_scene: PackedScene = preload("res://scenes/Card.tscn")

#########################################
########    DRAW DECK    ################
#########################################
# The current round's deck
var deck: DeckResource
# CardType of each card waiting to be drawn; the last one is the top
var draw_pile: Array[int] = []

#########################################
########    PLAYER HAND  ################
#########################################
var player_hand: Array[Card]
var cards_for_discard: Array[Card]
const BASE_ACTIONS: int = 2
const BASE_DISCARDS: int = 1
const BASE_HAND: int = 5
# Width each pile takes at the sides of the window
const PILE_MARGIN: float = 220.0
var actions_used: int = 0
var discards_used: int = 0
var currently_selected_card: Card = null

# Grid positioning system
var card_container: Control = null
var grid_columns: int = BASE_HAND
var card_spacing: Vector2 = Vector2(5, 0) # Horizontal spacing between cards
var card_grid_slots: Array[Dictionary] = [] # {position: Vector2, card: Card, occupied: bool}
var camera: Camera3D = null # Reference to the main camera for raycasting

#########################################
########   DISCARD PILE  ################
#########################################
var discard_pile: Array[int] = []

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	# Get reference to the card container
	card_container = get_node("/root/Game/GameplayUI/GridContainer")
	
	# Get reference to the camera for raycasting
	camera = get_node("/root/Game/Camera3D")
	
	# Initialize the grid
	initialize_grid()
	player.skills_changed.connect(_on_skills_changed)
	get_viewport().size_changed.connect(_place_slots)
	
	setup_round(LevelResource.for_round(1).deck)
	hud.discard_pile_pressed.connect(_on_discard_pile_pressed)

var targeting_mode_card: Card = null
var targeting_input_cooldown: int = 0
var qte_scene = preload("res://scenes/QTEGauge.tscn")
var is_qte_active: bool = false
# Last pointer position seen over the board (not over a card)
var hover_position: Vector2 = Vector2(-1, -1)

@onready var enemy_manager: EnemyManager = get_node("/root/Game/EnemyManager")
@onready var hex_grid: HexGrid = get_node("/root/Game/World/HexGrid")
@onready var hud: HUD = get_node("/root/Game/HUD")
@onready var player: Player = get_node("/root/Game/PlayerTower")

# Which enemy each attack card can hit
const CARD_TARGETS = {
	CardType.Pawn: EnemyManager.EnemyClass.Pawn,
	CardType.Knight: EnemyManager.EnemyClass.Knight,
	CardType.Bishop: EnemyManager.EnemyClass.Bishop,
	CardType.King: EnemyManager.EnemyClass.King,
	CardType.Queen: EnemyManager.EnemyClass.Queen,
}

const TARGET_NAMES = {
	CardType.Pawn: "pawns",
	CardType.Knight: "knights",
	CardType.Bishop: "bishops",
	CardType.King: "kings",
	CardType.Queen: "queens",
}

# Cards only work on the player's turn and while no QTE is running
func can_act() -> bool:
	return GameManager.state == GameManager.GameState.PlayerTurn and not is_qte_active

func start_halo_qte(card: Card):
	is_qte_active = true
	var resource: CardResource = card.card_resource
	# The card is spent as soon as the gauge opens, so it cannot open a second one
	destroy_card_after_use(card)
	var qte = qte_scene.instantiate()
	card_container.add_child(qte)
	qte.global_position = Vector2(card_container.size.x / 2.0, card_container.size.y / 2.0)
	
	qte.qte_result.connect(func(success): _on_halo_qte_result(success, resource))

func _on_halo_qte_result(success: bool, resource: CardResource):
	is_qte_active = false
	var above: Vector3 = player.position + Vector3(0, 4.5, 0)
	enemy_manager.show_text(above, "CRITICAL!" if success else "MISS!", Color.GOLD if success else Color.RED)
	if success:
		resource.halo()
	else:
		var player_tower = get_node("/root/Game/PlayerTower")
		if player_tower:
			player_tower.damage_player(1)


func start_special_targeting(card: Card):
	targeting_mode_card = card
	targeting_input_cooldown = 10 # Prevent immediate firing from the same click

func cancel_targeting() -> void:
	targeting_mode_card = null
	hex_grid.clear_highlights()

func clear_selection() -> void:
	if currently_selected_card != null:
		currently_selected_card.deselect()
		currently_selected_card = null
	cancel_targeting()

func max_actions() -> int:
	return BASE_ACTIONS + player.skill_bonus("actions")

func max_discards() -> int:
	return BASE_DISCARDS + player.skill_bonus("discards")

func hand_size() -> int:
	return BASE_HAND + player.skill_bonus("hand")

# A bigger hand gets its new slot at once. A smaller one waits for the next
# round, when the hand is taken back.
func _on_skills_changed() -> void:
	if hand_size() > card_grid_slots.size():
		_resize_grid()

# Rebuilds the slots, keeping the cards that are in them
func _resize_grid() -> void:
	var held: Array = player_hand.duplicate()
	grid_columns = hand_size()
	initialize_grid()
	for i in held.size():
		add_card_to_grid(held[i], i)

# Takes the cards back and shuffles a fresh deck
func setup_round(round_deck: DeckResource) -> void:
	end_turn()
	for card in player_hand.duplicate():
		remove_card_from_grid(card)
		card.queue_free()
	_resize_grid()
	deck = round_deck
	draw_pile = deck.card_types()
	draw_pile.append_array(player.unlocked_cards())
	draw_pile.shuffle()
	discard_pile.clear()
	actions_used = 0
	discards_used = 0

func start_player_turn() -> void:
	actions_used = 0
	discards_used = 0
	fill_hand()

# Takes one of the turn's actions, or says there are none left
func try_use_action() -> bool:
	if actions_used >= max_actions():
		hud.show_message("No actions left!")
		return false
	actions_used += 1
	return true

# Draws until the hand is full, reshuffling the discard pile when the deck runs out
func fill_hand() -> void:
	while true:
		var slot = get_next_available_slot()
		if slot < 0: return
		if draw_pile.is_empty():
			if discard_pile.is_empty(): return
			draw_pile = discard_pile.duplicate()
			discard_pile.clear()
			draw_pile.shuffle()
			hud.show_reshuffle()
		await draw_card_to_slot(draw_pile.pop_back(), slot)

# Nothing stays selected or marked once the turn is over
func end_turn() -> void:
	clear_selection()
	for card in cards_for_discard:
		card.deselect_for_discard()
	cards_for_discard.clear()

func _process(_delta: float) -> void:
	# Decrement cooldown timer
	if targeting_input_cooldown > 0:
		targeting_input_cooldown -= 1
	
	# Visualize targeting (continuous update, not input-based)
	if targeting_mode_card != null:
		var ground_hover_pos = get_ground_position_at(hover_position)
		if ground_hover_pos != null:
			var coord = hex_grid.world_to_axial(Vector3(ground_hover_pos.x, 0, ground_hover_pos.z))
			hex_grid.highlight_tiles(coord, targeting_mode_card.card_resource.area_radius)
	
	update_target_markers()
	hud.set_turn_info(max_actions() - actions_used, max_actions(), draw_pile.size(), discard_pile.size(),
		GameManager.state == GameManager.GameState.PlayerTurn)

# Marks every enemy the selected card can hit, and the one under the pointer
func update_target_markers() -> void:
	var card: Card = currently_selected_card
	var hovered: Enemy = null
	if card != null and can_act() and CARD_TARGETS.has(card.card_type):
		hovered = pick_target(hover_position, card.card_type)
	for enemy in enemy_manager.enemies_in_play:
		var marker := Enemy.Marker.NONE
		if card != null and can_act() and can_target(card.card_type, enemy):
			marker = Enemy.Marker.HOVERED if enemy == hovered else Enemy.Marker.VALID
		enemy.set_marker(marker)

# Handle world input (only fires if GUI didn't consume the event)
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		hover_position = event.position
		return
	
	if not event is InputEventMouseButton:
		# Handle keyboard inputs
		if event.is_action_pressed("Execute Discard"):
			if can_act(): discard_cards()
			get_viewport().set_input_as_handled()
		return
	
	# Only process mouse button press events
	if not event.pressed or not can_act():
		return
	
	# Handle targeting mode clicks
	if targeting_mode_card != null:
		if event.button_index == MOUSE_BUTTON_LEFT and targeting_input_cooldown == 0:
			var ground_click_pos = get_ground_position_at(event.position)
			if ground_click_pos != null and try_use_action():
				var card := targeting_mode_card
				card.finish_special_attack(ground_click_pos)
				cancel_targeting()
				destroy_card_after_use(card)
				get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			clear_selection()
			get_viewport().set_input_as_handled()
	
	# Handle enemy attack clicks
	elif currently_selected_card != null:
		if event.button_index == MOUSE_BUTTON_LEFT:
			click_board(event.position)
			get_viewport().set_input_as_handled()

# Attacks what is under screen_pos with the selected card, or says why it cannot
func click_board(screen_pos: Vector2) -> void:
	var card: Card = currently_selected_card
	if card == null or not CARD_TARGETS.has(card.card_type): return
	var target := pick_target(screen_pos, card.card_type)
	if target != null:
		card.attack_enemy(target)
		return
	var under := get_enemies_at(screen_pos)
	if under.is_empty(): return
	var enemy: Enemy = under[0]
	if enemy_manager.is_hidden(enemy):
		hud.show_message("Hidden by fog")
	elif enemy.enemy_class != CARD_TARGETS[card.card_type]:
		hud.show_message("This card only attacks %s" % TARGET_NAMES[card.card_type])
	else:
		hud.show_message("That enemy is already going down")

func can_target(card_type: CardType, enemy: Enemy) -> bool:
	return CARD_TARGETS.has(card_type) \
		and enemy.enemy_class == CARD_TARGETS[card_type] \
		and not enemy.is_doomed() \
		and not enemy_manager.is_hidden(enemy)

# The nearest enemy under screen_pos that the card can hit, looking past the others
func pick_target(screen_pos: Vector2, card_type: CardType) -> Enemy:
	for enemy in get_enemies_at(screen_pos):
		if can_target(card_type, enemy):
			return enemy
	return null

func get_ground_position_at(screen_pos: Vector2):
	if camera == null: return null
	var from = camera.project_ray_origin(screen_pos)
	var dir = camera.project_ray_normal(screen_pos)
	var ground_plane = Plane(Vector3.UP, 0)
	return ground_plane.intersects_ray(from, dir)

# Every enemy whose click box is under screen_pos, nearest first
func get_enemies_at(screen_pos: Vector2) -> Array[Enemy]:
	var found: Array[Enemy] = []
	if camera == null: return found
	var from = camera.project_ray_origin(screen_pos)
	var to = from + camera.project_ray_normal(screen_pos) * 1000.0
	var space_state = camera.get_world_3d().direct_space_state
	var query = PhysicsRayQueryParameters3D.create(from, to)
	var excluded: Array[RID] = []
	while true:
		query.exclude = excluded
		var result = space_state.intersect_ray(query)
		if result.is_empty(): break
		if result.collider is Enemy:
			found.append(result.collider)
		excluded.append(result.rid)
	return found

func draw_card_to_slot(card_type: CardType, slot: int):
	var card: Card = card_scene.instantiate()
	card.card_resource = get_card_resource(card_type)
	card_container.add_child(card)
	add_card_to_grid(card, slot)
	
	# It comes out of the draw pile
	card.global_position = hud.deck_position()
	
	# Animate card into position and wait for it to complete
	await card.animate_draw_to_position()

func get_card_resource(card_type: CardType) -> CardResource:
	match card_type:
		CardType.Pawn:
			return preload("res://resources/cards/attack_pawn.tres")
		CardType.Knight:
			return preload("res://resources/cards/attack_knight.tres")
		CardType.Bishop:
			return preload("res://resources/cards/attack_bishop.tres")
		CardType.Queen:
			return preload("res://resources/cards/attack_queen.tres")
		CardType.King:
			return preload("res://resources/cards/attack_king.tres")
		CardType.Fog:
			return preload("res://resources/cards/fog.tres")
		CardType.Halo:
			return preload("res://resources/cards/halo.tres")
		CardType.Moat:
			return preload("res://resources/cards/moat.tres")
		CardType.Cannonball:
			return preload("res://resources/cards/cannonball.tres")
		CardType.Landmines:
			return preload("res://resources/cards/landmines.tres")
		_:
			return null


# Initialize grid slots
func initialize_grid() -> void:
	card_grid_slots.clear()
	for i in range(grid_columns):
		card_grid_slots.append({
			"position": _slot_position(i),
			"card": null,
			"occupied": false
		})

# Centered in the container. In a narrow window the cards close up so a big
# hand stays clear of the deck and discard piles.
func _slot_position(index: int) -> Vector2:
	var card_width := 150.0
	var room: float = card_container.get_viewport_rect().size.x - 2 * PILE_MARGIN
	var step: float = minf(card_width + card_spacing.x, (room - card_width) / (grid_columns - 1))
	var total_width := card_width + step * (grid_columns - 1)
	return Vector2((card_container.size.x - total_width) / 2.0 + index * step, 0)

func _place_slots() -> void:
	for i in card_grid_slots.size():
		card_grid_slots[i]["position"] = _slot_position(i)
		var card: Card = card_grid_slots[i]["card"]
		if card:
			card.base_position = card_grid_slots[i]["position"]
			card.position = card.base_position

# Position existing cards that are already in the scene
func position_existing_cards() -> void:
	var children = card_container.get_children()
	for i in range(min(children.size(), card_grid_slots.size())):
		if children[i] is Card:
			add_card_to_grid(children[i], i)

# Get the next available grid slot index
func get_next_available_slot() -> int:
	for i in range(card_grid_slots.size()):
		if not card_grid_slots[i]["occupied"]:
			return i
	return -1

# Add a card to a specific grid slot
func add_card_to_grid(card: Card, slot_index: int = -1) -> void:
	if slot_index == -1:
		slot_index = get_next_available_slot()
	
	if slot_index == -1 or slot_index >= card_grid_slots.size():
		push_error("No available grid slot for card")
		return
	
	# Set card's grid slot
	card.grid_slot_index = slot_index
	card.base_position = card_grid_slots[slot_index]["position"]
	
	# Position the card
	card.position = card.base_position
	
	# Mark slot as occupied
	card_grid_slots[slot_index]["card"] = card
	card_grid_slots[slot_index]["occupied"] = true
	
	# Add to cards in hand if not already there
	if not player_hand.has(card):
		player_hand.append(card)

# Remove a card from the grid (keeps slot empty)
func remove_card_from_grid(card: Card) -> void:
	var slot_index = card.grid_slot_index
	if slot_index >= 0 and slot_index < card_grid_slots.size():
		card_grid_slots[slot_index]["card"] = null
		card_grid_slots[slot_index]["occupied"] = false
	
	player_hand.erase(card)

func destroy_card_after_use(card: Card):
	discard_pile.append(card.card_type)
	remove_card_from_grid(card)
	cards_for_discard.erase(card)
	if currently_selected_card == card:
		currently_selected_card = null
	if targeting_mode_card == card:
		cancel_targeting()
	card.destroy()

# Position all cards in hand to their assigned grid slots
func position_cards() -> void:
	for card in player_hand:
		if card.grid_slot_index >= 0 and card.grid_slot_index < card_grid_slots.size():
			card.position = card.base_position

# Throws away the marked cards and draws their replacements
func discard_cards():
	if not can_act() or cards_for_discard.is_empty(): return
	discards_used += cards_for_discard.size()
	for card in cards_for_discard.duplicate():
		destroy_card_after_use(card)
	fill_hand()

func _on_discard_pile_pressed() -> void:
	if not can_act(): return
	if cards_for_discard.is_empty():
		hud.show_message("Right-click a card to mark it for discard")
	else:
		discard_cards()

# Handle card selection - ensures only one card is selected at a time
func select_card_for_play(card: Card) -> void:
	if card.card_resource.is_autoplay or card.spent or not can_act(): return
	# Don't let play cards while discarding
	if len(cards_for_discard) > 0:
		hud.show_message("Discard or unmark your red cards first")
		return
	# If clicking the same card, deselect it
	if currently_selected_card == card:
		clear_selection()
		return
	
	# Switching cards drops the previous one, including any cannonball aim
	clear_selection()
	Audio.play("select")
	card.select_for_play()
	currently_selected_card = card
	
	if card.card_type == CardType.Cannonball:
		start_special_targeting(card)

func select_card_for_discard(card: Card) -> void:
	if card.card_resource.is_autoplay or card.spent or not can_act(): return
	# Don't let discard while playing cards
	if currently_selected_card != null:
		hud.show_message("Deselect your card before discarding")
		return
	
	# If clicking the same card, deselect it
	if cards_for_discard.has(card):
		card.deselect_for_discard()
		cards_for_discard.erase(card)
		return
	
	# Limits only apply when marking another card
	if actions_used > 0:
		hud.show_message("You can't discard after playing a card")
		return
	if discards_used + cards_for_discard.size() >= max_discards():
		hud.show_message("Only %d discard per turn" % max_discards())
		return
	
	# Select the new card
	Audio.play("select")
	card.select_for_discard()
	cards_for_discard.append(card)
