extends Node

const SAVES_DIR := "user://My Precious Save Data/"
const SCREENSHOTS_DIR := "user://Screenshots/"
const CHARACTERS := "characters/"
const WORLD := "world/"
const STATS := "stats.json"
const ID_CHARS := "abcdefghijklmnopqrstuvwxyz0123456789"

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(SAVES_DIR)
	DirAccess.make_dir_recursive_absolute(SAVES_DIR+CHARACTERS)
	DirAccess.make_dir_recursive_absolute(SAVES_DIR+WORLD)
	DirAccess.make_dir_recursive_absolute(SCREENSHOTS_DIR)

func random_string(length : int) -> String:
	var result := ""
	for i in length:
		result += ID_CHARS[randi() % ID_CHARS.length()]
	return result

func save_screenshot(txt: String, html: String):
	DisplayServer.clipboard_set(txt)
	var stamp = Time.get_datetime_string_from_system().replace(":", "-")
	var txtFile := FileAccess.open(SCREENSHOTS_DIR + "/" + stamp + ".txt", FileAccess.WRITE)
	txtFile.store_string(txt)
	txtFile.close()
	var htmlFile := FileAccess.open(SCREENSHOTS_DIR + "/" + stamp + ".html", FileAccess.WRITE)
	htmlFile.store_string(html)
	htmlFile.close()

func save_stats(data : Dictionary) -> void:
	var file = FileAccess.open(SAVES_DIR + STATS, FileAccess.WRITE)
	if file == null:
		push_error("Could not save stats: " + str(FileAccess.get_open_error()))
		return
	file.store_string(JSON.stringify(data, "\t"))
	file.close()

func get_stats() -> Variant:
	return _load_json(SAVES_DIR + STATS)

func save_new_character(data : Dictionary) -> void:
	var fileName = str(data.get("name", "")).validate_filename().left(10)
	if fileName == "":
		fileName = "character"
	fileName += "_" + random_string(6)
	save_character(data,fileName)

func save_character(data : Dictionary, filename : String) -> void:
	var file = FileAccess.open(SAVES_DIR + CHARACTERS + filename + ".json", FileAccess.WRITE)
	if file == null:
		push_error("Could not save character: " + str(FileAccess.get_open_error()))
		return
	file.store_string(JSON.stringify(data, "\t"))
	file.close()

func get_character_files() -> PackedStringArray:
	return DirAccess.get_files_at(SAVES_DIR+CHARACTERS)

func get_world_files() -> PackedStringArray:
	return DirAccess.get_files_at(SAVES_DIR+WORLD)

func get_character(file: String) -> Variant:
	return _load_json(SAVES_DIR + CHARACTERS + file + ".json")

func get_world(file: String) -> Variant:
	return _load_json(SAVES_DIR + WORLD + file + ".json")

func get_world_bin(file: String) -> PackedByteArray:
	return FileAccess.get_file_as_bytes(SAVES_DIR + WORLD + file + ".bin")

func _load_json(path: String, fallback: Variant = null) -> Variant:
	if not FileAccess.file_exists(path):
		return fallback

	var text := FileAccess.get_file_as_string(path)
	if text.is_empty():
		var error := FileAccess.get_open_error()
		if error != OK:
			push_warning("Could not read %s: %s" % [path, error_string(error)])
		return fallback

	var json := JSON.new()
	if json.parse(text) != OK:
		push_warning("Bad JSON in %s at line %d: %s" % [path, json.get_error_line(), json.get_error_message()])
		return fallback

	return json.data

func save_world(data : PackedByteArray, fileName : String) -> void:
	if fileName == "":
		return
	var file = FileAccess.open(SAVES_DIR + WORLD + fileName + ".bin", FileAccess.WRITE)
	if file == null:
		push_error("Could not save world: " + str(FileAccess.get_open_error()))
		return
	file.store_buffer(data)
	file.close()

func save_world_metadata(data : Dictionary, fileName : String) -> void:
	var file = FileAccess.open(SAVES_DIR + WORLD + fileName + ".json", FileAccess.WRITE)
	if file == null:
		push_error("Could not save character: " + str(FileAccess.get_open_error()))
		return
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
