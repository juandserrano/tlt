class_name SaveGame extends RefCounted

# Named save slots, one JSON file each, and the sound settings.

const VERSION: int = 1
const GAME_SCENE = "res://scenes/game.tscn"
const MENU_SCENE = "res://scenes/MainMenu.tscn"

# Tests point this somewhere else so they never touch the real saves
static var dir: String = "user://saves"
# The slot being played; "" when the game scene was started on its own
static var slot: String = ""
# A loaded save waiting for the game scene to apply it
static var pending: Dictionary = {}

static func path(save_name: String) -> String:
	return dir.path_join("slot_%s.json" % save_name)

# Letters, digits, spaces, - and _, so the name is always a valid file name
static func clean_name(text: String) -> String:
	var other := RegEx.create_from_string("[^\\p{L}\\p{N} _-]")
	return other.sub(text, "", true).strip_edges().left(24).strip_edges()

static func exists(save_name: String) -> bool:
	return FileAccess.file_exists(path(save_name))

static func default_name() -> String:
	var number := 1
	while exists("Save %d" % number):
		number += 1
	return "Save %d" % number

# Writes beside the old file first, so a failed write does not destroy it
static func write(save_name: String, data: Dictionary) -> bool:
	DirAccess.make_dir_recursive_absolute(dir)
	var stored := data.duplicate()
	stored["version"] = VERSION
	stored["saved_at"] = Time.get_unix_time_from_system()
	var temporary := path(save_name) + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null: return false
	file.store_string(JSON.stringify(stored, "\t"))
	var failed := file.get_error() != OK
	file.close()
	if failed: return false
	return DirAccess.rename_absolute(temporary, path(save_name)) == OK

# Removes one slot, readable or not
static func delete(save_name: String) -> bool:
	if not exists(save_name): return false
	DirAccess.remove_absolute(path(save_name) + ".tmp")
	return DirAccess.remove_absolute(path(save_name)) == OK

# {"data": ...} or {"error": "what to tell the player"}
static func read(save_name: String) -> Dictionary:
	if not exists(save_name):
		return {"error": "Save \"%s\" was not found" % save_name}
	var damaged := {"error": "Save \"%s\" is damaged and cannot be loaded" % save_name}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path(save_name))) != OK or not json.data is Dictionary:
		return damaged
	var data: Dictionary = json.data
	var version = data.get("version", 0.0)
	if not version is float:
		return damaged
	if version < VERSION:
		return {"error": "Save \"%s\" is from an older version and cannot be loaded" % save_name}
	if version > VERSION:
		return {"error": "Save \"%s\" is from a newer version of the game" % save_name}
	for key in ["round", "health", "xp_hundredths", "level", "skill_points", "saved_at"]:
		if not data.get(key) is float:
			return damaged
	if data.round < 1 or data.health < 1 or data.xp_hundredths < 0 or data.skill_points < 0 \
			or data.level < 1 or data.level > Player.MAX_LEVEL or not data.get("skills") is Array:
		return damaged
	var skills: Array[String] = []
	for id in data.skills:
		if not id is String or not Skills.ALL.has(id) or id == Skills.ROOT:
			return damaged
		if not skills.has(id):
			skills.append(id)
	data.skills = skills
	return {"data": data}

# Every slot, the latest first; unreadable ones carry "error" instead of "data"
static func list() -> Array:
	var found := []
	if not DirAccess.dir_exists_absolute(dir): return found
	for file in DirAccess.get_files_at(dir):
		if not file.begins_with("slot_") or not file.ends_with(".json"): continue
		var save_name := file.trim_prefix("slot_").trim_suffix(".json")
		var entry := read(save_name)
		entry["name"] = save_name
		found.append(entry)
	found.sort_custom(func(a, b): return _saved_at(a) > _saved_at(b))
	return found

static func _saved_at(entry: Dictionary) -> float:
	return entry.data.saved_at if entry.has("data") else 0.0

# The most recent slot that can be loaded, or ""
static func latest() -> String:
	for entry in list():
		if entry.has("data"): return entry.name
	return ""

#########################################
########   SOUND SETTINGS  ##############
#########################################

static func is_on(setting: String) -> bool:
	var config := ConfigFile.new()
	if config.load(dir.path_join("settings.cfg")) != OK: return true
	return config.get_value("audio", setting, true) != false

static func set_on(setting: String, on: bool) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var config := ConfigFile.new()
	config.load(dir.path_join("settings.cfg"))
	config.set_value("audio", setting, on)
	config.save(dir.path_join("settings.cfg"))
	apply_settings()

# The buses come from default_bus_layout.tres
static func apply_settings() -> void:
	for setting in ["Music", "Sound"]:
		var bus := AudioServer.get_bus_index(setting)
		if bus >= 0:
			AudioServer.set_bus_mute(bus, not is_on(setting))
