extends Node

var selected : int = 0
var currentMenu : Menu = Menu.main_menu
var optionsWiki : Array[String] = []
var optionsCharacterSelect : Array[String] = []
var optionsCharacterSelectFiles : Array[String] = []
var currentScroll = 0

enum Menu{
	main_menu,
	wiki,
	character_select,
	create_a_character,
	load_world
}

const OPTIONS_MAIN_MENU : Array[String] = ["Play","Wiki", "Exit"]

func _ready() -> void:
	generate_wiki_list()
	generate_character_select_list()
	generate_stats()
	rerender()

func generate_stats():
	var stats = SaveDirector.get_stats()
	if stats != null:
		return
	stats = {}
	stats.set("starting_version", ProjectSettings.get_setting("application/config/version"))
	stats.set("starting_time", Time.get_datetime_string_from_system(true, true))
	stats.set("global_seed", randi() as int)
	SaveDirector.save_stats(stats)

func generate_wiki_list():
	optionsWiki = []
	optionsWiki.append("README.txt")
	for file in DirAccess.get_files_at("res://dev/"):
		if file.ends_with(".txt"):
			optionsWiki.append(file)
	optionsWiki.append("Back")
	
func generate_character_select_list():
	optionsCharacterSelect.clear()
	optionsCharacterSelectFiles.clear()
	optionsCharacterSelect.append("Create A Character")
	for file in SaveDirector.get_character_files():
		if file.ends_with(".json"):
			var parsed = SaveDirector.get_character(file.get_basename())
			if parsed is Dictionary:
				optionsCharacterSelectFiles.append(file.get_basename())
				optionsCharacterSelect.append(str(parsed.get("name", file.get_basename())))
	optionsCharacterSelect.append("Back")

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("Scroll Down"):
		currentScroll += 1
		AudioDirector.playSound(AudioDirector.SoundType.scroll)
		rerender()
	elif event.is_action_pressed("Scroll Up"):
		var temp = currentScroll
		currentScroll = max(currentScroll - 1,0)
		if temp != currentScroll:
			AudioDirector.playSound(AudioDirector.SoundType.scroll)
		rerender()
	elif event.is_action_pressed("Up"):
		var temp = selected
		selected = max(selected - 1, 0)
		if temp != selected:
			AudioDirector.playSound(AudioDirector.SoundType.hover)
		currentScroll = 0
		rerender()
	elif event.is_action_pressed("Down"):
		var temp = selected
		match(currentMenu):
			Menu.main_menu:
				selected = min(selected + 1, OPTIONS_MAIN_MENU.size() - 1)
			Menu.wiki:
				selected = min(selected + 1, optionsWiki.size() - 1)
			Menu.character_select:
				selected = min(selected + 1, optionsCharacterSelect.size() - 1)
		if temp != selected:
			AudioDirector.playSound(AudioDirector.SoundType.hover)
		currentScroll = 0
		rerender()
	elif event.is_action_pressed("Action"):
		match(currentMenu):
			Menu.main_menu:
				match(OPTIONS_MAIN_MENU[selected]):
					"Play":
						setMenu(Menu.character_select)
					"Wiki":
						setMenu(Menu.wiki)
					"Exit":
						get_tree().quit()
			Menu.wiki:
				match(optionsWiki[selected]):
					"Back":
						setMenu(Menu.main_menu)
			Menu.character_select:
				match(optionsCharacterSelect[selected]):
					"Create A Character":
						open_character_form()
					"Back":
						setMenu(Menu.main_menu)
					_:
						var node : Game_Director = Game_Director.new()
						add_child(node)
						node.playerFileName = optionsCharacterSelectFiles[selected-1]
						setMenu(Menu.load_world)
						await get_tree().process_frame
						if node.startGame():
							node.reparent(get_tree().root)
							get_tree().current_scene = node
							queue_free()
						else:
							node.queue_free()
							setMenu(Menu.main_menu)
					
func setMenu(menu: Menu) -> void:
	currentMenu = menu
	currentScroll = 0
	selected = 0
	rerender()
	AudioDirector.playSound(AudioDirector.SoundType.select)

func open_character_form() -> void:
	setMenu(Menu.create_a_character)
	var form := TUI_Form.new()
	form.title = "NEW CHARACTER"
	form.arrangement = Tui.window_type.popup
	form.submitText = "Create"
	form.backText = "Cancel"
	form.fields = [
		{"type": TUI_Form.field_type.line_edit, "key": "name", "label": "Name", "value": "My Name"},
		{"type": TUI_Form.field_type.dropdown, "key": "difficulty", "label": "Difficulty", "options": ["Easy", "Normal","Hard","Wanted"], "value": "Normal"},
		{"type": TUI_Form.field_type.checkmark, "key": "one_life", "label": "One Life", "value": false},
		{"type": TUI_Form.field_type.dropdown, "key": "free_hat", "label": "Free Hat!", "options": ["Nah","Clownfish Beanie", "Bucket Hat","I♥TUI Cap","Bunny Ears","Mask w/ Printed Teeth","Spiky Wig"], "value": "Nah"},
	]
	form.submitted.connect(on_character_submitted)
	form.cancelled.connect(on_character_cancelled)
	set_process_input(false)
	add_child(form)

func on_character_submitted(data : Dictionary) -> void:
	SaveDirector.save_new_character(data)
	generate_character_select_list()
	set_process_input(true)
	setMenu(Menu.character_select)

func on_character_cancelled() -> void:
	set_process_input(true)
	setMenu(Menu.character_select)

func rerender() -> void:
	match currentMenu:
		Menu.main_menu:
			Tui.draw_window("MINUS WORLD", Tui.window_type.popup)
			Tui.draw_subwindow_list(OPTIONS_MAIN_MENU, selected, Tui.window_type.popup, Tui.list_style.bullet_point)
			if Terminal.probe_done and not Terminal.kitty_supported:
				Tui.draw_absolute_string("Terminal lacks key release support, use kitty/foot/ghostty", 0, Terminal.buffer_height - 1)
		Menu.wiki:
			Tui.draw_window("WIKI", Tui.window_type.left)
			Tui.draw_subwindow_list(optionsWiki, selected, Tui.window_type.left, Tui.list_style.numbered)
			if optionsWiki[selected].contains(".txt"):
				Tui.draw_window("File", Tui.window_type.right)
				if optionsWiki[selected] == "README.txt":
					Tui.draw_subwindow_string(FileAccess.get_file_as_string("res://README.txt"), Tui.window_type.right, currentScroll)
				else:
					Tui.draw_subwindow_string(FileAccess.get_file_as_string("res://dev/" + str(optionsWiki[selected])), Tui.window_type.right, currentScroll)
		Menu.character_select:
			Tui.draw_window("SELECT A CHARACTER", Tui.window_type.left)
			Tui.draw_subwindow_list(optionsCharacterSelect, selected, Tui.window_type.left, Tui.list_style.bullet_point)
		Menu.load_world:
			Tui.draw_window("", Tui.window_type.popup)
			Tui.draw_subwindow_string("Loading. . .", Tui.window_type.popup, currentScroll)
	Terminal.render()
