extends Node

signal terminal_resized(term_width: int, term_height: int)

const TERM_SIZE_CHECK_INTERVAL = 1
const ESC := "\u001b"
const TERMINALS := [
	["kitty"],
	["alacritty", "-e"],
	["foot"],
	["wezterm", "start", "--"],
	["ghostty", "-e"],
	["konsole", "-e"],
	["gnome-terminal", "--wait", "--"],
	["xterm", "-e"],
]

const PALETTE_16 := [
	Vector3i(0, 0, 0),
	Vector3i(205, 0, 0),
	Vector3i(0, 205, 0),
	Vector3i(205, 205, 0),
	Vector3i(0, 0, 238),
	Vector3i(205, 0, 205),
	Vector3i(0, 205, 205),
	Vector3i(229, 229, 229),
	Vector3i(127, 127, 127),
	Vector3i(255, 0, 0),
	Vector3i(0, 255, 0),
	Vector3i(255, 255, 0),
	Vector3i(92, 92, 255),
	Vector3i(255, 0, 255),
	Vector3i(0, 255, 255),
	Vector3i(255, 255, 255),
]

var compat_mode := false:
	set(value):
		compat_mode = value
		ansi_cache.clear()
		prev_rows.fill("")
var term_width := 80
var term_height := 24
var term_buffer : PackedStringArray
var buffer_width := 0
var buffer_height := 0
var prev_rows : PackedStringArray
var ansi_cache := {}
var term_process_id := -1
var term_text_prior_to_game := ""
var timer_to_check_resized_term := 0.0
var stdin_thread := Thread.new()
var kitty_supported := false
var probe_done := false
var pending := ""
var esc_timer := 0.0
var mouse_cell := Vector2i(-1, -1)
var mouse_captured := false

func _ready() -> void:
	if relaunch_in_terminal():
		return
	term_text_prior_to_game = sh("stty -g < /dev/tty").strip_edges()
	sh("stty -icanon -echo min 1 time 0 < /dev/tty")
	update_size()
	printraw(ESC + "[?1049h" + ESC + "[?25l" + ESC + "[?1007l" + ESC + "[?1000h" + ESC + "[?1003h" + ESC + "[?1006h")
	printraw(ESC + "[?u" + ESC + "[c")
	reset_buffer()
	stdin_thread.start(read_stdin_loop)

func _process(delta: float) -> void:
	if term_process_id > 0:
		if not OS.is_process_running(term_process_id):
			get_tree().quit()
		return
	if pending == ESC:
		esc_timer -= delta
		if esc_timer <= 0:
			pending = ""
			tap_key(KEY_ESCAPE)
			
	timer_to_check_resized_term -= delta
	if timer_to_check_resized_term <= 0:
		timer_to_check_resized_term = TERM_SIZE_CHECK_INTERVAL
		update_size()

func _exit_tree() -> void:
	if term_process_id > 0:
		return
	if kitty_supported:
		printraw(ESC + "[<u")
	sh("stty %s < /dev/tty" % (term_text_prior_to_game if term_text_prior_to_game != "" else "sane"))
	printraw(ESC + "[?1049h" + ESC + "[?25l" + ESC + "[?1007l" + ESC + "[?1000h" + ESC + "[?1003h" + ESC + "[?1006h")


func clear() -> void:
	printraw(ESC + "[2J" + ESC + "[H")
	prev_rows.resize(buffer_height)
	prev_rows.fill("")

func reset_buffer() -> void:
	if term_width != buffer_width or term_height != buffer_height:
		buffer_width = term_width
		buffer_height = term_height
		term_buffer.resize(buffer_width * buffer_height)
		clear()
	term_buffer.fill(" ")

func set_cell(x: int, y: int, ch: String, color := Color.WHITE) -> void:
	if x < 0 or y < 0 or x >= buffer_width or y >= buffer_height:
		return
	var i := y * buffer_width + x
	if ch.is_empty():
		term_buffer[i] = ""
		return
	if term_buffer[i] == "":
		if x > 0:
			term_buffer[i - 1] = " "
	elif x + 1 < buffer_width and term_buffer[i + 1] == "":
		term_buffer[i + 1] = " "
	var cell := ch.left(1)
	if color != Color.WHITE:
		cell += color.to_html(false)
	term_buffer[i] = cell

func get_char(x: int, y: int) -> String:
	if x < 0 or y < 0 or x >= buffer_width or y >= buffer_height:
		return ""
	return term_buffer[y * buffer_width + x].left(1)

func get_color(x: int, y: int) -> Color:
	if x < 0 or y < 0 or x >= buffer_width or y >= buffer_height:
		return Color.WHITE
	var cell := term_buffer[y * buffer_width + x]
	if cell.length() == 1:
		return Color.WHITE
	return Color.html(cell.substr(1))

func ansi_for(hex: String) -> String:
	if not ansi_cache.has(hex):
		var c := Color.html(hex)
		if compat_mode:
			ansi_cache[hex] = ESC + "[0;%dm" % nearest_16(c)
		else:
			ansi_cache[hex] = ESC + "[0;38;2;%d;%d;%dm" % [c.r8, c.g8, c.b8]
	return ansi_cache[hex]

func nearest_16(c: Color) -> int:
	var best := 0
	var best_dist := 1 << 30
	for i in PALETTE_16.size():
		var p: Vector3i = PALETTE_16[i]
		var dr := c.r8 - p.x
		var dg := c.g8 - p.y
		var db := c.b8 - p.z
		var dist := dr * dr + dg * dg + db * db
		if dist < best_dist:
			best_dist = dist
			best = i
	return 30 + best if best < 8 else 90 + best - 8

func row_to_string(y: int) -> String:
	var parts := PackedStringArray()
	var last_hex := ""
	var start := y * buffer_width
	for i in range(start, start + buffer_width):
		var cell := term_buffer[i]
		var hex := ""
		var ch := cell
		if cell.length() > 1:
			hex = cell.substr(1)
			ch = cell.left(1)
		if hex != last_hex:
			parts.append(ESC + "[0m" if hex == "" else ansi_for(hex))
			last_hex = hex
		parts.append(ch)
	if last_hex != "":
		parts.append(ESC + "[0m")
	return "".join(parts)

func render() -> void:
	if buffer_width == 0 or buffer_height == 0:
		return
	var out := PackedStringArray()
	for y in buffer_height:
		var row := row_to_string(y)
		if row == prev_rows[y]:
			continue
		prev_rows[y] = row
		out.append(ESC + "[%d;1H" % (y + 1))
		out.append(row)
	if not out.is_empty():
		printraw("".join(out))
	reset_buffer()


func read_stdin_loop() -> void:
	while true:
		var bytes := OS.read_buffer_from_stdin(1)
		if bytes.is_empty():
			OS.delay_msec(5)
			continue
		handle_input_bytes.call_deferred(bytes)

func handle_input_bytes(bytes: PackedByteArray) -> void:
	pending += char(bytes[0])
	parse_pending()

func parse_pending() -> void:
	if pending == "":
		return
	if pending[0] != ESC:
		var c := pending.unicode_at(0)
		pending = ""
		if c < 128:
			tap_key(map_codepoint(c), c)
		return
	if pending.length() == 1:
		esc_timer = 0.05
		return
	if pending[1] != "[" and pending[1] != "O":
		pending = pending.substr(1)
		tap_key(KEY_ESCAPE)
		parse_pending()
		return
	if pending.length() < 3:
		return
	var last := pending.unicode_at(pending.length() - 1)
	if last >= 0x40 and last <= 0x7E:
		var seq := pending
		pending = ""
		handle_csi(seq.substr(2, seq.length() - 3), seq[seq.length() - 1])

func send_wheel(button: MouseButton) -> void:
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = button
		e.pressed = pressed
		Input.parse_input_event(e)

func handle_csi(params: String, final: String) -> void:
	if params.begins_with("?"):
		if final == "u" and not kitty_supported:
			kitty_supported = true
			printraw(ESC + "[>27u")
		return
	if params.begins_with("<"):
		if final == "M" or final == "m":
			var nums := params.substr(1).split(";")
			var btn := int(nums[0])
			var x := int(nums[1]) - 1
			var y := int(nums[2]) - 1
			if btn & 32 != 0:
				mouse_cell = Vector2i(x, y)
			var wheel := btn & 67
			if wheel == 64:
				send_wheel(MOUSE_BUTTON_WHEEL_UP)
			elif wheel == 65:
				send_wheel(MOUSE_BUTTON_WHEEL_DOWN)
			elif btn & 32 == 0:
				var mouse_button = MouseButton.MOUSE_BUTTON_NONE
				match btn:
					0: mouse_button = MOUSE_BUTTON_LEFT
					1: mouse_button = MOUSE_BUTTON_MIDDLE
					2: mouse_button = MOUSE_BUTTON_RIGHT
					3: mouse_button = MOUSE_BUTTON_XBUTTON1
				if mouse_button != MouseButton.MOUSE_BUTTON_NONE:
					var e := InputEventMouseButton.new()
					e.button_index = mouse_button
					e.pressed = final == "M"
					Input.parse_input_event(e)
		return



	var parts := params.split(";")
	var event := 1
	if parts.size() > 1:
		var mod_event := parts[1].split(":")
		if mod_event.size() > 1:
			event = int(mod_event[1])

	var keycode := 0
	match final:
		"A": keycode = KEY_UP
		"B": keycode = KEY_DOWN
		"C": keycode = KEY_RIGHT
		"D": keycode = KEY_LEFT
		"u": keycode = map_codepoint(int(parts[0].split(":")[0]))
	if keycode == 0:
		return

	if kitty_supported:
		var unicode := int(parts[2].split(":")[0]) if parts.size() > 2 else 0
		send_key(keycode, event != 3, event == 2, unicode)
	else:
		tap_key(keycode)

func map_codepoint(c: int) -> int:
	match c:
		13, 10: return KEY_ENTER
		27: return KEY_ESCAPE
		9: return KEY_TAB
		127: return KEY_BACKSPACE
	if c >= 97 and c <= 122:
		return c - 32
	return c

func send_key(keycode: int, pressed: bool, echo := false, unicode := 0) -> void:
	var e := InputEventKey.new()
	e.keycode = keycode
	e.physical_keycode = keycode
	e.unicode = unicode
	e.pressed = pressed
	e.echo = echo
	Input.parse_input_event(e)

func tap_key(keycode: int, unicode := 0) -> void:
	send_key(keycode, true, false, unicode)
	send_key(keycode, false)


func update_size() -> void:
	var out := sh("stty size < /dev/tty").strip_edges().split(" ")
	if out.size() != 2:
		return
	var r := int(out[0])
	var c := int(out[1])
	if r != term_height or c != term_width:
		term_height = r
		term_width = c
		terminal_resized.emit(term_width, term_height)


func sh(cmd: String) -> String:
	var out := []
	OS.execute("sh", ["-c", cmd], out)
	return String(out[0]) if out.size() > 0 else ""


func string_to_quote(s: String) -> String:
	return "'" + s.replace("'", "'\\''") + "'"


func relaunch_in_terminal() -> bool:
	if "--in-terminal" in OS.get_cmdline_user_args():
		return false

	var cmd: Array = []
	for t in TERMINALS:
		if OS.execute("which", [t[0]], []) == 0:
			cmd = t.duplicate()
			break
	if cmd.is_empty():
		push_error("No known terminal found in PATH")
		get_tree().quit()
		return true

	var prog: String = cmd.pop_front()
	var inner := "%s --display-driver headless --path %s -- --in-terminal; stty sane" % [
		string_to_quote(OS.get_executable_path()),
		string_to_quote(ProjectSettings.globalize_path("res://")),
	]
	cmd.append_array(["sh", "-c", inner])

	term_process_id = OS.create_process(prog, cmd)
	if term_process_id <= 0:
		push_error("Failed to launch terminal")
		get_tree().quit()
		return true
	get_window().mode = Window.MODE_MINIMIZED
	return true

func ansi256(n: int) -> String:
	if n < 16:
		var base := ["000000","cd0000","00cd00","cdcd00","0000ee","cd00cd","00cdcd","e5e5e5","7f7f7f","ff0000","00ff00","ffff00","5c5cff","ff00ff","00ffff","ffffff"]
		return base[n]
	if n >= 232:
		var g := 8 + (n - 232) * 10
		return Color8(g, g, g).to_html(false)
	n -= 16
	var steps := [0, 95, 135, 175, 215, 255]
	return Color8(steps[n / 36], steps[(n / 6) % 6], steps[n % 6]).to_html(false)

func parse_sgr(params: String, color: String) -> String:
	if params == "":
		return "ffffff"
	var p := params.split(";")
	var i := 0
	while i < p.size():
		var n := int(p[i])
		if n == 0 or n == 39:
			color = "ffffff"
		elif n == 38 and i + 1 < p.size():
			if p[i + 1] == "2" and i + 4 < p.size():
				color = Color8(int(p[i + 2]), int(p[i + 3]), int(p[i + 4])).to_html(false)
				i += 4
			elif p[i + 1] == "5" and i + 2 < p.size():
				color = ansi256(int(p[i + 2]))
				i += 2
		elif n >= 30 and n <= 37:
			color = ansi256(n - 30)
		elif n >= 90 and n <= 97:
			color = ansi256(n - 90 + 8)
		i += 1
	return color

func screenshot():
	var stamp := Time.get_datetime_string_from_system().replace(":", "-")
	var txt := PackedStringArray()
	var html := PackedStringArray()
	for row in prev_rows:
		var line := ""
		var color := "ffffff"
		var spanColor := ""
		var i := 0
		while i < row.length():
			var ch := row[i]
			if ch == "\u001b":
				var j := i + 1
				if j < row.length() and row[j] == "[":
					j += 1
					var params := ""
					while j < row.length() and not (row.unicode_at(j) >= 64 and row.unicode_at(j) <= 126):
						params += row[j]
						j += 1
					if j < row.length() and row[j] == "m":
						color = parse_sgr(params, color)
					i = j + 1
				else:
					i += 1
				continue
			line += ch
			if color != spanColor:
				if spanColor != "":
					html.append("</span>")
				html.append("<span style=\"color:#" + color + "\">")
				spanColor = color
			if ch == "&":
				html.append("&amp;")
			elif ch == "<":
				html.append("&lt;")
			elif ch == ">":
				html.append("&gt;")
			elif isWide(ch):
				html.append("<span class=\"w\">" + ch + "</span>")
			else:
				html.append(ch)
			i += 1
		if spanColor != "":
			html.append("</span>")
		html.append("\n")
		txt.append(line)
	var head := "<!DOCTYPE html><html><head><meta charset=\"utf-8\"><style>body{background:#111;margin:0;padding:8px}pre{font-family:'Sarasa Mono SC','Noto Sans Mono CJK SC','MS Gothic',monospace;font-size:14px;line-height:1.2;white-space:pre;font-variant-ligatures:none;font-kerning:none;color:#ddd;margin:0}.w{display:inline-block;width:2ch;text-align:center;overflow:hidden}</style></head><body><pre>"
	SaveDirector.save_screenshot("\n".join(txt),head + "".join(html) + "</pre></body></html>")

func isWide(ch: String) -> bool:
	var c := ch.unicode_at(0)
	return (c >= 0x1100 && c <= 0x115F) || (c >= 0x2E80 && c <= 0xA4CF) || (c >= 0xAC00 && c <= 0xD7A3) || (c >= 0xF900 && c <= 0xFAFF) || (c >= 0xFE30 && c <= 0xFE6F) || (c >= 0xFF00 && c <= 0xFF60) || (c >= 0xFFE0 && c <= 0xFFE6)
