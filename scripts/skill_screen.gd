class_name SkillScreen extends CanvasLayer

# The skill tree screen. The game is paused while it is open.

const BRANCH_COLORS = {
	"root": Color(1, 0.8, 0),
	"war": Color(0.71, 0.25, 0.25),
	"bastion": Color(0.31, 0.65, 0.41),
	"wisdom": Color(0.27, 0.47, 0.82),
	"command": Color(0.71, 0.49, 0.22),
}
const ACTIVE_COLOR = Color(0.31, 0.82, 0.47)
const UNLOCKABLE_COLOR = Color(0.92, 0.78, 0.29)
const GOLD = Color(1, 0.8, 0.2)
const NODE_RADIUS = 30.0
# What the tree covers, in tree coordinates, and the space the header takes
const BOUNDS = Rect2(-660, -510, 1300, 1150)
const HEADER = 110.0
const FONT = preload("res://resources/fonts/Lato-Regular.ttf")

var view: Control
var close_button: Button
var pan: Vector2
var zoom: float = 1.0
var hovered: String = ""
var icons := {}

@onready var player: Player = get_node("../PlayerTower")
@onready var card_manager: CardManager = get_node("../CardManager")

func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	for skill in Skills.ALL.values():
		icons[skill.icon] = load("res://resources/textures/skills/%s.png" % skill.icon)
	view = Control.new()
	view.set_anchors_preset(Control.PRESET_FULL_RECT)
	view.mouse_filter = Control.MOUSE_FILTER_STOP
	view.draw.connect(_draw_tree)
	view.gui_input.connect(_on_view_input)
	view.resized.connect(view.queue_redraw)
	add_child(view)
	close_button = Button.new()
	close_button.text = "X"
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.add_theme_font_override("font", FONT)
	close_button.add_theme_font_size_override("font_size", 36)
	close_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	close_button.offset_left = -90
	close_button.offset_right = -30
	close_button.offset_top = 24
	close_button.offset_bottom = 84
	close_button.pressed.connect(close)
	view.add_child(close_button)

func is_open() -> bool:
	return visible

# Only on the player's turn or between rounds, and never over a gauge
func can_open() -> bool:
	if card_manager.is_qte_active or get_tree().paused: return false
	if get_node("../GameManager").transitioning: return false
	return GameManager.state in [GameManager.GameState.PlayerTurn, GameManager.GameState.RoundWon]

func open() -> void:
	if visible or not can_open(): return
	card_manager.clear_selection()
	visible = true
	hovered = ""
	_reset_view()
	get_tree().paused = true
	view.queue_redraw()

func close() -> void:
	if not visible: return
	visible = false
	get_tree().paused = false
	# What was spent on the victory screen is kept even if the player leaves there
	if GameManager.state == GameManager.GameState.RoundWon:
		get_node("../GameManager").autosave()

func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo: return
	if visible and (event.keycode == KEY_K or event.keycode == KEY_ESCAPE):
		close()
	elif not visible and event.keycode == KEY_K and can_open():
		open()
	else:
		return
	get_viewport().set_input_as_handled()

# The whole tree fits the window when it opens
func _reset_view() -> void:
	var size := view.size
	zoom = clampf(minf(size.x / BOUNDS.size.x, (size.y - HEADER) / BOUNDS.size.y), 0.3, 1.0)
	pan = BOUNDS.get_center()

func _origin() -> Vector2:
	return Vector2(view.size.x / 2.0, (view.size.y + HEADER) / 2.0)

# Where a skill is drawn on the screen
func node_position(id: String) -> Vector2:
	return _origin() + (Skills.ALL[id].pos - pan) * zoom

func skill_at(point: Vector2) -> String:
	for id in Skills.ALL:
		if node_position(id).distance_to(point) <= NODE_RADIUS * zoom:
			return id
	return ""

# Left click learns a skill, or gives it back if it is already learnt
func click_skill(id: String) -> void:
	if id == "" or id == Skills.ROOT: return
	if player.has_skill(id):
		player.refund(id)
	else:
		player.unlock(id)
	view.queue_redraw()

func _on_view_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		if event.button_mask & MOUSE_BUTTON_MASK_RIGHT:
			pan = (pan - event.relative / zoom).clamp(BOUNDS.position, BOUNDS.end)
		hovered = skill_at(event.position)
		view.queue_redraw()
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			click_skill(skill_at(event.position))
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom = minf(zoom + 0.1, 2.0)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom = maxf(zoom - 0.1, 0.3)
		hovered = skill_at(event.position)
		view.queue_redraw()

func _text(at: Vector2, text: String, size: int, color: Color) -> void:
	view.draw_string_outline(FONT, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 6, Color.BLACK)
	view.draw_string(FONT, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

func _draw_tree() -> void:
	view.draw_rect(Rect2(Vector2.ZERO, view.size), Color(0.07, 0.06, 0.1))
	for id in Skills.ALL:
		var skill = Skills.ALL[id]
		for other in skill.requires:
			var color: Color = Color(BRANCH_COLORS[skill.branch], 0.65)
			if player.has_skill(id) and player.has_skill(other):
				color = GOLD
			view.draw_line(node_position(id), node_position(other), color, 5.0 * zoom, true)
	for id in Skills.ALL:
		var skill = Skills.ALL[id]
		var at := node_position(id)
		var radius: float = NODE_RADIUS * zoom * (1.2 if id == hovered else 1.0)
		var color: Color = Color(BRANCH_COLORS[skill.branch].darkened(0.3), 1.0)
		if id == Skills.ROOT:
			color = GOLD
		elif player.has_skill(id):
			color = ACTIVE_COLOR
		elif player.can_unlock(id):
			color = UNLOCKABLE_COLOR
		if id == hovered:
			view.draw_circle(at, radius + 8.0 * zoom, Color(GOLD, 0.35))
		view.draw_circle(at, radius, color)
		view.draw_arc(at, radius, 0, TAU, 48, Color.BLACK, 2.0, true)
		var side := radius * 1.7
		view.draw_texture_rect(icons[skill.icon], Rect2(at - Vector2(side, side) / 2.0, Vector2(side, side)), false)
	_text(Vector2(30, 60), "Skill Points: %d" % player.skill_points, 44, GOLD)
	_text(Vector2(30, 96), "Level %d   |   K: close   |   Right mouse: pan   |   Wheel: zoom" % player.level, 22, Color.LIGHT_GRAY)
	_draw_tooltip()

# What the hovered skill does, and why it can or cannot be taken
func _tooltip_lines(id: String) -> Array:
	var skill = Skills.ALL[id]
	var lines := [skill.title, skill.desc]
	if id == Skills.ROOT:
		return lines
	if skill.effect == "card":
		lines.append("The card joins your deck from the next round")
	lines.append("Cost: %d   |   Level: %d" % [skill.cost, skill.level])
	if player.has_skill(id):
		var reason: String = player.refund_block_reason(id)
		lines.append("Click to refund" if reason == "" else reason)
	else:
		var reason: String = player.unlock_block_reason(id)
		lines.append("Click to learn" if reason == "" else reason)
	return lines

func _draw_tooltip() -> void:
	if hovered == "": return
	var lines := _tooltip_lines(hovered)
	var width := 0.0
	for line in lines:
		width = maxf(width, FONT.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x)
	var box := Rect2(node_position(hovered) + Vector2(40, -20), Vector2(width + 28, lines.size() * 30 + 16))
	# Stays inside the window
	if box.end.x > view.size.x:
		box.position.x = node_position(hovered).x - 40 - box.size.x
	box.position.y = clampf(box.position.y, 0, view.size.y - box.size.y)
	view.draw_rect(box, Color(0, 0, 0, 0.95))
	view.draw_rect(box, GOLD, false, 2.0)
	for i in lines.size():
		var color := GOLD if i == 0 else Color.WHITE
		view.draw_string(FONT, box.position + Vector2(14, 30 + i * 30), lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, color)
