extends Node

const SAVES_DIR := "user://My Precious Save Data/"
const CHARACTERS := "characters/"
const WORLD := "world/"
const ID_CHARS := "abcdefghijklmnopqrstuvwxyz0123456789"

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(SAVES_DIR)
	DirAccess.make_dir_recursive_absolute(SAVES_DIR+CHARACTERS)
	DirAccess.make_dir_recursive_absolute(SAVES_DIR+WORLD)

func random_string(length : int) -> String:
	var result := ""
	for i in length:
		result += ID_CHARS[randi() % ID_CHARS.length()]
	return result
	
func save_character(data : Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(SAVES_DIR)
	var fileName = str(data.get("name", "")).validate_filename().left(10)
	if fileName == "":
		fileName = "character"
	fileName += "_" + random_string(6)
	var file = FileAccess.open(SAVES_DIR + CHARACTERS + fileName + ".json", FileAccess.WRITE)
	if file == null:
		push_error("Could not save character: " + str(FileAccess.get_open_error()))
		return
	file.store_string(JSON.stringify(data, "\t"))
	file.close()

func get_character_files() -> PackedStringArray:
	return DirAccess.get_files_at(SAVES_DIR+CHARACTERS)

func get_character(file: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string(SAVES_DIR + CHARACTERS + file))
