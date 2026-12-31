class_name GameMenu extends CanvasLayer

# The main menu and, inside a game, the pause menu (Esc).

const FONT = preload("res://resources/fonts/Lato-Regular.ttf")

# True for the copy inside the game scene
@export var in_game: bool = false

# "root", "new", "load" or "delete"
var page: String = "root"
var background: ColorRect
var column: VBoxContainer
var message: Label
var name_field: LineEdit
# The slot the "delete" page asks about
var doomed: String = ""

func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	background = ColorRect.new()
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	background.color = Color(0.07, 0.06, 0.1, 0.97 if in_game else 1.0)
	background.theme = Theme.new()
	background.theme.default_font = FONT
	background.theme.default_font_size = 28
	background.theme.set_stylebox("normal", "Button", _box(Color(0.1, 0.08, 0.2), Color(0.55, 0.52, 0.7)))
	background.theme.set_stylebox("hover", "Button", _box(Color(0.22, 0.18, 0.4), Color(1, 0.85, 0.4)))
	background.theme.set_stylebox("pressed", "Button", _box(Color(0.22, 0.18, 0.4), Color(1, 0.85, 0.4)))
	add_child(background)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	background.add_child(center)
	column = VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	center.add_child(column)
	SaveGame.apply_settings()
	if not in_game:
		open()

func _box(fill: Color, border: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(2)
	box.set_corner_radius_all(8)
	box.set_content_margin_all(8)
	return box

func is_open() -> bool:
	return visible

func open() -> void:
	visible = true
	get_tree().paused = true
	show_page("root")

func close() -> void:
	if not in_game: return
	visible = false
	get_tree().paused = false

func show_page(which: String) -> void:
	page = which
	for child in column.get_children():
		column.remove_child(child)
		child.queue_free()
	name_field = null
	_label("The Last Tower", 72, Color(1, 0.8, 0.2))
	match page:
		"root": _root_page()
		"new": _new_page()
		"load": _load_page()
		"delete": _delete_page()
	message = _label("", 26, Color(1, 0.6, 0.4))
	if page == "root" and not in_game:
		var broken := SaveGame.list().filter(func(e): return e.has("error")).size()
		if broken > 0:
			message.text = "%d save(s) cannot be read - see Load game" % broken

func _root_page() -> void:
	if in_game:
		_button("Resume", close)
		_button("Save game", save)
	elif SaveGame.latest() != "":
		_button("Continue", func(): load_slot(SaveGame.latest()))
	_button("New game", func(): show_page("new"))
	_button("Load game", func(): show_page("load"))
	for setting in ["Music", "Sound"]:
		_button("%s: %s" % [setting, "ON" if SaveGame.is_on(setting) else "OFF"], func():
			SaveGame.set_on(setting, not SaveGame.is_on(setting))
			show_page("root"))
	if in_game:
		_button("Main menu", to_main_menu)
	_button("Quit", func(): get_tree().quit())
	if in_game:
		_label("The game saves itself between rounds. Loading returns to the start of the round.\nH: enemy health   |   K: skills   |   Wheel: zoom", 20, Color.LIGHT_GRAY)

func _new_page() -> void:
	_label("Name of your save", 28, Color.WHITE)
	name_field = LineEdit.new()
	name_field.placeholder_text = SaveGame.default_name()
	name_field.max_length = 24
	name_field.custom_minimum_size = Vector2(440, 52)
	name_field.alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_field.text_submitted.connect(func(_text): new_game(name_field.text))
	column.add_child(name_field)
	name_field.grab_focus()
	_button("Start", func(): new_game(name_field.text))
	_button("Back", func(): show_page("root"))

func _load_page() -> void:
	var saves := SaveGame.list()
	if saves.is_empty():
		_label("There are no saved games yet", 28, Color.LIGHT_GRAY)
	else:
		var scroll := ScrollContainer.new()
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.custom_minimum_size = Vector2(680, minf(saves.size() * 62.0, 372.0))
		column.add_child(scroll)
		var rows := VBoxContainer.new()
		rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rows.add_theme_constant_override("separation", 10)
		scroll.add_child(rows)
		for entry in saves:
			var text: String = "%s  -  cannot be loaded" % entry.name
			if entry.has("data"):
				text = "%s  -  round %d, level %d" % [entry.name, entry.data.round, entry.data.level]
			var row := HBoxContainer.new()
			row.alignment = BoxContainer.ALIGNMENT_CENTER
			row.add_theme_constant_override("separation", 10)
			rows.add_child(row)
			_button(text, load_slot.bind(entry.name), row)
			_button("Delete", ask_delete.bind(entry.name), row).custom_minimum_size.x = 130
	_button("Back", func(): show_page("root"))

func _delete_page() -> void:
	_label("Delete the save \"%s\"?" % doomed, 36, Color.WHITE)
	_label("This cannot be undone.", 26, Color.LIGHT_GRAY)
	if doomed == SaveGame.slot:
		_label("It is the game you are playing, which will no longer be saved.", 26, Color.LIGHT_GRAY)
	_button("Delete save", delete_slot)
	_button("Cancel", func(): show_page("load"))

func ask_delete(save_name: String) -> void:
	doomed = save_name
	show_page("delete")

func delete_slot() -> void:
	var deleted := SaveGame.delete(doomed)
	# Or the next autosave would bring it back
	if deleted and doomed == SaveGame.slot:
		SaveGame.slot = ""
	show_page("load")
	if not deleted:
		message.text = "Could not delete \"%s\"" % doomed

func _label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	column.add_child(label)
	return label

func _button(text: String, action: Callable, parent: Control = null) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(440, 52)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.pressed.connect(action)
	(parent if parent else column).add_child(button)
	return button

# The button with this text on the page shown now, or null
func find_button(text: String) -> Button:
	for button in column.find_children("*", "Button", true, false):
		if button.text == text:
			return button
	return null

func new_game(typed: String) -> void:
	var save_name := SaveGame.clean_name(typed)
	if save_name == "":
		save_name = SaveGame.default_name()
	if SaveGame.exists(save_name):
		message.text = "There is already a save called \"%s\"" % save_name
		return
	var fresh := {"round": 1, "health": Player.BASE_HEALTH, "xp_hundredths": 0, "level": 1, "skill_points": 0, "skills": []}
	if not SaveGame.write(save_name, fresh):
		message.text = "Could not create the save"
		return
	load_slot(save_name)

# Stays on this page with a message if the save cannot be used
func load_slot(save_name: String) -> void:
	var entry := SaveGame.read(save_name)
	if entry.has("error"):
		message.text = entry.error
		return
	SaveGame.slot = save_name
	SaveGame.pending = entry.data
	_change_scene(SaveGame.GAME_SCENE)

func to_main_menu() -> void:
	SaveGame.slot = ""
	_change_scene(SaveGame.MENU_SCENE)

func _change_scene(scene: String) -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(scene)

func save() -> void:
	var gm: GameManager = get_node("../GameManager")
	var text := gm.save_now()
	if visible:
		message.text = text
	else:
		gm.hud.show_message(text)

# Ctrl+O: back to the last save of the slot being played
func reload() -> void:
	if SaveGame.slot == "":
		get_node("../GameManager").hud.show_message("No save slot: start a game from the menu")
		return
	var entry := SaveGame.read(SaveGame.slot)
	if entry.has("error"):
		if not visible: open()
		message.text = entry.error
		return
	load_slot(SaveGame.slot)

func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo: return
	var saving: bool = in_game and event.ctrl_pressed and event.keycode == KEY_S
	var loading: bool = in_game and event.ctrl_pressed and event.keycode == KEY_O
	var escaping: bool = event.keycode == KEY_ESCAPE and (in_game or page != "root")
	if not saving and not loading and not escaping: return
	# First, because loading takes this node out of the tree
	get_viewport().set_input_as_handled()
	if saving:
		save()
	elif loading:
		reload()
	elif visible and page == "delete":
		show_page("load")
	elif visible and page != "root":
		show_page("root")
	elif visible:
		close()
	else:
		open()
