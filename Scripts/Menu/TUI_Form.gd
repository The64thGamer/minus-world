extends Node
class_name TUI_Form

signal submitted(data : Dictionary)
signal cancelled

enum field_type{
	label,
	checkmark,
	dropdown,
	line_edit
}

var title : String = ""
var arrangement : Tui.window_type = Tui.window_type.popup
var submitText : String = "Submit"
var backText : String = "Back"
var fields : Array[Dictionary] = []
var values : Array = []
var selected : int = 0
var editing : bool = false

func _ready() -> void:
	for field in fields:
		values.append(get_default_value(field))
	selected = 0
	if not is_selectable(selected):
		move_selection(1)
	rerender()

func get_default_value(field : Dictionary) -> Variant:
	match(field.get("type", field_type.label)):
		field_type.checkmark:
			return field.get("value", false)
		field_type.dropdown:
			var options : Array = field.get("options", [])
			if options.is_empty():
				return ""
			return field.get("value", options[0])
		field_type.line_edit:
			return str(field.get("value", ""))
	return null

func is_selectable(row : int) -> bool:
	if row >= fields.size():
		return true
	return fields[row].get("type", field_type.label) != field_type.label

func move_selection(direction : int) -> void:
	var row = selected + direction
	while row >= 0 and row < fields.size() + 2:
		if is_selectable(row):
			selected = row
			return
		row += direction

func cycle_dropdown(direction : int) -> void:
	if selected >= fields.size():
		return
	if fields[selected].get("type", field_type.label) != field_type.dropdown:
		return
	var options : Array = fields[selected].get("options", [])
	if options.is_empty():
		return
	var index = posmod(options.find(values[selected]) + direction, options.size())
	values[selected] = options[index]

func activate() -> void:
	if selected == fields.size():
		submit()
		return
	if selected == fields.size() + 1:
		cancel()
		return
	match(fields[selected].get("type", field_type.label)):
		field_type.checkmark:
			values[selected] = not values[selected]
		field_type.dropdown:
			cycle_dropdown(1)
		field_type.line_edit:
			editing = true

func submit() -> void:
	var data := {}
	for i in fields.size():
		var field = fields[i]
		if field.get("type", field_type.label) == field_type.label:
			continue
		data[field.get("key", field.get("label", str(i)))] = values[i]
	submitted.emit(data)
	queue_free()

func cancel() -> void:
	cancelled.emit()
	queue_free()

func handle_typing(event : InputEvent) -> void:
	if not (event is InputEventKey and event.pressed):
		return
	var text : String = values[selected]
	if event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER or event.keycode == KEY_ESCAPE:
		editing = false
	elif event.keycode == KEY_BACKSPACE:
		values[selected] = text.left(text.length() - 1)
	elif event.unicode >= 32 and event.unicode != 127:
		values[selected] = text + char(event.unicode)
	else:
		return
	rerender()

func _input(event : InputEvent) -> void:
	get_viewport().set_input_as_handled()
	if editing:
		handle_typing(event)
		return
	if event.is_action_pressed("Up"):
		move_selection(-1)
	elif event.is_action_pressed("Down"):
		move_selection(1)
	elif event.is_action_pressed("Left"):
		cycle_dropdown(-1)
	elif event.is_action_pressed("Right"):
		cycle_dropdown(1)
	elif event.is_action_pressed("Action"):
		activate()
	else:
		return
	if is_queued_for_deletion():
		return
	rerender()

func get_row_text(row : int) -> String:
	if row == fields.size():
		return submitText
	if row == fields.size() + 1:
		return backText
	var field = fields[row]
	var label : String = field.get("label", "")
	match(field.get("type", field_type.label)):
		field_type.checkmark:
			return ("[x] " if values[row] else "[ ] ") + label
		field_type.dropdown:
			return label + ": " + str(values[row]) + " ▼"
		field_type.line_edit:
			var cursor = "_" if editing and row == selected else ""
			return label + ": " + str(values[row]) + cursor
	return label

func draw_row(row : int, x : int, y : int, width : int) -> void:
	var final = get_row_text(row)
	if row == selected:
		final = "> " + final + " <"
	Tui.draw_absolute_string(final.left(width).rpad(width), x, y)

func rerender() -> void:
	var width = Tui.get_width(arrangement) - Tui.margin * 2 + 1
	var posX = Tui.get_posX(arrangement) + Tui.margin
	var posY = Tui.get_posY(arrangement) + Tui.margin
	var bottom = Tui.get_posY(arrangement) + Tui.get_height(arrangement) - Tui.margin
	Tui.draw_window(title, arrangement)
	for i in fields.size():
		draw_row(i, posX, posY + i, width)
	draw_row(fields.size(), posX, bottom - 1, width)
	draw_row(fields.size() + 1, posX, bottom, width)
	Terminal.render()
