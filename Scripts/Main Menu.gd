extends Node

var selected : int = 0
var currentMenu : Menu = Menu.main_menu
var optionsWiki : Array[String] = []
var currentScroll = 0

enum Menu{
	main_menu,
	wiki
}

const OPTIONS_MAIN_MENU : Array[String] = ["Wiki", "Exit"]


func _ready() -> void:
	generate_wiki_list()
	rerender()

func generate_wiki_list():
	optionsWiki.append("README.txt")
	for file in DirAccess.get_files_at("res://dev/"):
		if file.ends_with(".txt"):
			optionsWiki.append(file)
	optionsWiki.append("Back")

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("Scroll Down"):
		currentScroll += 1
		rerender()
	elif event.is_action_pressed("Scroll Up"):
		currentScroll = max(currentScroll - 1,0)
		rerender()
	elif event.is_action_pressed("Up"):
		selected = max(selected - 1, 0)
		currentScroll = 0
		rerender()
	elif event.is_action_pressed("Down"):
		match(currentMenu):
			Menu.main_menu:
				selected = min(selected + 1, OPTIONS_MAIN_MENU.size() - 1)
			Menu.wiki:
				selected = min(selected + 1, optionsWiki.size() - 1)
		currentScroll = 0
		rerender()
	elif event.is_action_pressed("Action"):
		match(currentMenu):
			Menu.main_menu:
				match(OPTIONS_MAIN_MENU[selected]):
					"Wiki":
						setMenu(Menu.wiki)
					"Exit":
						get_tree().quit()
			Menu.wiki:
				match(optionsWiki[selected]):
					"Back":
						setMenu(Menu.main_menu)

func setMenu(menu: Menu) -> void:
	currentMenu = menu
	currentScroll = 0
	selected = 0
	rerender()

func rerender() -> void:
	match currentMenu:
		Menu.main_menu:
			Tui.draw_window("MINUS WORLD", Tui.window_type.popup)
			Tui.draw_subwindow_list(OPTIONS_MAIN_MENU, selected, Tui.window_type.popup, Tui.list_style.numbered)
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

	Terminal.render()
