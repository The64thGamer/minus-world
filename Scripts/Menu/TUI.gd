extends Node

enum window_type{
	full,
	left,
	right,
	top_left,
	top_right,
	bottom_left,
	bottom_right,
	center,
	popup,
}
enum list_style{
	basic,
	bullet_point,
	numbered
}
const margin = 3

func get_width(arrangement : window_type) -> int:
	var width = Terminal.buffer_width-1
	match (arrangement):
		window_type.left, window_type.right, window_type.top_left, window_type.top_right, window_type.bottom_left, window_type.bottom_right, window_type.center, window_type.popup:
			return width / 2
	return width

func get_height(arrangement : window_type) -> int:
	var height = Terminal.buffer_height-1
	match (arrangement):
		window_type.top_left, window_type.top_right, window_type.bottom_left, window_type.bottom_right, window_type.popup:
			return height / 2
	return height

func get_posX(arrangement : window_type) -> int:
	match (arrangement):
		window_type.right, window_type.top_right, window_type.bottom_right:
			return get_width(arrangement)
		window_type.center, window_type.popup:
			return get_width(arrangement) / 2
	return 0

func get_posY(arrangement : window_type) -> int:
	match (arrangement):
		window_type.bottom_left, window_type.bottom_right:
			return get_height(arrangement)
		window_type.popup:
			return get_height(arrangement) / 2
	return 0

func draw_window(title: String, arrangement: window_type):
	var height = get_height(arrangement)
	var width = get_width(arrangement)
	var posX = get_posX(arrangement)
	var posY = get_posY(arrangement)
	
	for i in width + 1:
		Terminal.set_cell(posX + i,posY,"─")
		Terminal.set_cell(posX + i,posY + height,"─")
	for i in height + 1:
		Terminal.set_cell(posX,posY + i,"│")
		Terminal.set_cell(posX + width,posY + i,"│")
		
	Terminal.set_cell(posX,posY,"┌")
	Terminal.set_cell(posX + width,posY,"┐")
	Terminal.set_cell(posX + width,posY + height,"┘")
	Terminal.set_cell(posX,posY + height,"└")
	
	if title != "":
		var center = posX + (width / 2) - (title.length() / 2) - 1
		draw_absolute_string(" " + title + " ", center, posY)

func draw_absolute_string(text: String, x: int, y: int):
	for i in text.length():
		Terminal.set_cell(x+i,y,text[i])

func wrap_text(text: String, width: int) -> PackedStringArray:
	var lines := PackedStringArray()
	if width <= 0:
		return lines
	for paragraph in text.split("\n"):
		var line := ""
		for word in paragraph.split(" ", false):
			var rest := word
			while rest.length() > width:
				if line != "":
					lines.append(line)
					line = ""
				lines.append(rest.left(width))
				rest = rest.substr(width)
			if line == "":
				line = rest
			elif line.length() + 1 + rest.length() <= width:
				line += " " + rest
			else:
				lines.append(line)
				line = rest
		lines.append(line)
	return lines

func draw_subwindow_string(text: String, arrangement: window_type, scroll: int = 0):
	var height = get_height(arrangement) - margin * 2 + 1
	var width = get_width(arrangement) - margin * 2 + 1
	var posX = get_posX(arrangement) + margin
	var posY = get_posY(arrangement) + margin
	var lines := wrap_text(text, width)
	scroll = clampi(scroll, 0, maxi(lines.size() - height, 0))
	var more_above = scroll > 0
	var more_below = scroll + height < lines.size()
	for i in mini(lines.size() - scroll, height):
		var line := lines[i + scroll]
		if i == 0 and more_above:
			line = "▲ scroll up ▲"
		elif i == height - 1 and more_below:
			line = "▼ scroll down ▼"
		draw_absolute_string(line.left(width), posX, posY + i)
	
func draw_subwindow_list(list: Array[String], selected: int, arrangement: window_type, style: list_style):
	var height = get_height(arrangement) - margin * 2 + 1
	var width = get_width(arrangement) - margin * 2 + 1
	var posX = get_posX(arrangement) + margin
	var posY = get_posY(arrangement) + margin
	for i in mini(list.size(), height):
		var final = list[i]
		if i == selected:
			final = "> " + final + " <"
		
		match(style):
			list_style.bullet_point:
				final = "• " + final
			list_style.numbered:
				final = str(i+1) + ". " + final
		
		draw_absolute_string(final, posX, posY + i)
