extends Node

var selected : int = 0
var options : Array[String] = ["View Devlogs", "Exit"]

func _ready() -> void:
	rerender()

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_up"):
		selected = max(selected - 1, 0)
		rerender()
	elif event.is_action_pressed("ui_down"):
		selected = min(selected + 1, options.size() - 1)
		rerender()
	elif event.is_action_pressed("ui_accept") and options[selected] == "Exit":
		get_tree().quit()

func rerender() -> void:
	Tui.draw_window("MINUS WORLD", Tui.window_type.popup)
	Tui.draw_subwindow_list(options, selected, Tui.window_type.popup, Tui.list_style.numbered)
	if Terminal.probe_done and not Terminal.kitty_supported:
		Tui.draw_absolute_string("Terminal lacks key release support, use kitty/foot/ghostty", 0, Terminal.buffer_height - 1)
	Terminal.render()
