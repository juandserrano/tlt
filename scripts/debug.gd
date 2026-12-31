class_name DebugTools extends Node

# Developer keys. A release export removes this node, so they do nothing there.
#   F1 show data   F2 next round   F3 one skill point   F4 restart
var enabled: bool = OS.is_debug_build()
var panel: Label

@onready var gm: GameManager = get_node("../GameManager")
@onready var card_manager: CardManager = get_node("../CardManager")
@onready var enemy_manager: EnemyManager = get_node("../EnemyManager")
@onready var player: Player = get_node("../PlayerTower")
@onready var hud: HUD = get_node("../HUD")

func _ready() -> void:
	if not enabled:
		queue_free()

func _input(event: InputEvent) -> void:
	if not enabled or not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_F1:
			_toggle_panel()
		KEY_F2:
			skip_round()
		KEY_F3:
			player.skill_points += 1
			hud.show_message("Skill points: %d" % player.skill_points)
		KEY_F4:
			gm.restart()
		_:
			return
	get_viewport().set_input_as_handled()

# Only between actions: never while enemies are moving or a gauge is open
func skip_round() -> void:
	if card_manager.is_qte_active or gm.transitioning: return
	if GameManager.state in [GameManager.GameState.PlayerTurn, GameManager.GameState.RoundWon]:
		gm.next_round()

func _toggle_panel() -> void:
	if panel:
		panel.queue_free()
		panel = null
		return
	panel = Label.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_font_size_override("font_size", 20)
	panel.add_theme_constant_override("outline_size", 6)
	panel.add_theme_color_override("font_outline_color", Color.BLACK)
	panel.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	panel.offset_left = -520
	panel.offset_right = -30
	panel.offset_top = 30
	hud.add_child(panel)

func _process(_delta: float) -> void:
	if not panel: return
	var names := CardManager.CardType.keys()
	var next_cards := card_manager.draw_pile.duplicate()
	next_cards.reverse()
	var classes := EnemyManager.EnemyClass.keys()
	var bag := []
	for kind in classes.size():
		bag.append("%s %d" % [classes[kind], enemy_manager.bag.count(kind)])
	panel.text = "\n".join([
		"State: %s" % GameManager.GameState.keys()[GameManager.state],
		"FPS: %d" % Engine.get_frames_per_second(),
		"On the board: %d" % enemy_manager.enemies_in_play.size(),
		"Bag: %s" % ", ".join(bag),
		"Next cards: %s" % ", ".join(next_cards.slice(0, 5).map(func(t): return names[t])),
		"Skill points: %d" % player.skill_points,
		"F2 next round   F3 point   F4 restart",
	])
