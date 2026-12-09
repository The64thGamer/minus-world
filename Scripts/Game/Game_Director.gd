extends Node
class_name Game_Director

const TILE_SIZE := Vector2i(10, 5)
const TILE_BYTES := 6

var playerFileName :String
var goodToGo = false
var camera : TermCam
var player : Player
var worldMeta
var worldBin : PackedByteArray
var tileCache = {}
var paused = false


func startGame() -> bool:
	if playerFileName == "":
		return false
	var playerData = SaveDirector.get_character(playerFileName)
	if playerData == null:
		return false
	if !playerData.has("posX") ||!playerData.has("posY") || !playerData.has("posZ") || !playerData.has("posW"):
		generatePlayerPosition(playerData)
		playerData = SaveDirector.get_character(playerFileName)
	
	var filename = str(playerData.get("posX") as int)+"_"+str(playerData.get("posY") as int)+"_"+str(playerData.get("posZ") as int)+"_"+str(playerData.get("posW") as int)
	worldMeta = SaveDirector.get_world(filename)
	
	if worldMeta == null:
		print(filename)
		WorldGenerator.create_world(playerData.get("posX") as int,playerData.get("posY") as int,playerData.get("posZ") as int,playerData.get("posW") as int)
		worldMeta = SaveDirector.get_world(filename)
		if worldMeta == null:
			return false
	
	worldBin = SaveDirector.get_world_bin(filename)
	if worldBin.size() != int(worldMeta["width"]) * int(worldMeta["height"]) * TILE_BYTES:
		return false
	
	if !playerData.has("floatX") ||!playerData.has("floatY"):
		generatePlayerFloats(playerData)
		playerData = SaveDirector.get_character(playerFileName)
	
	camera = TermCam.new()
	add_child(camera)
	player = Player.new()
	player.maxX = worldMeta.get("width")
	player.maxY = worldMeta.get("height")
	player.playerData = playerData
	player.playerFileName = playerFileName
	add_child(player)
	
	goodToGo = true
	return true

func _process(delta: float) -> void:
	if !goodToGo || paused:
		return
	
	renderTiles()
	renderText(0, "Player: %.2f, %.2f" % [player.position.x, player.position.y])
	renderText(1, "Camera: %.2f, %.2f" % [camera.position.x, camera.position.y])
	Terminal.set_cell(Terminal.buffer_width / 2, Terminal.buffer_height / 2, "@", Color.YELLOW)
	Terminal.render()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("Pause"):
		paused = !paused
	if event.is_action_pressed("Screenshot"):
		Terminal.screenshot()

func renderText(row: int, text: String):
	for i in text.length():
		Terminal.set_cell(i, row, text[i])
	
func getTile(id:int) -> Dictionary:
	if tileCache.has(id):
		return tileCache[id]
	var tile := {}
	var path := "res://assets/tiles/%d.json" % id
	if FileAccess.file_exists(path):
		var data = JSON.parse_string(FileAccess.get_file_as_string(path))
		if data is Dictionary && data.has("frames") && data["frames"].size() > 0:
			var frame = data["frames"][0]
			var colors := []
			for row in frame.get("colors", []):
				var rowColors := []
				for c in row:
					rowColors.append(Color.from_string(str(c), Color.WHITE))
				colors.append(rowColors)
			var cells := []
			for row in frame["glyphs"]:
				var rowCells := []
				for ch in row:
					rowCells.append(ch)
					if ch.unicode_at(0) >= 0x2E80:
						rowCells.append("")
				cells.append(rowCells)
			tile = {"glyphs": cells, "colors": colors}
	tileCache[id] = tile
	return tile

func renderTiles():
	var width := int(worldMeta["width"])
	var height := int(worldMeta["height"])
	var screen := Vector2i(Terminal.buffer_width, Terminal.buffer_height)
	var origin := Vector2i((camera.position * Vector2(TILE_SIZE)).floor()) - screen / 2
	
	for sy in screen.y:
		var wy := origin.y + sy
		var ty := floori(float(wy) / TILE_SIZE.y)
		var ly := posmod(wy, TILE_SIZE.y)
		for sx in screen.x:
			var wx := origin.x + sx
			var tx := floori(float(wx) / TILE_SIZE.x)
			var ch := " "
			var color := Color.WHITE
			if ty >= 0 && ty < height && tx >= 0 && tx < width:
				var tile := getTile(worldBin.decode_u16((ty * width + tx) * TILE_BYTES))
				if !tile.is_empty():
					var lx := posmod(wx, TILE_SIZE.x)
					var glyphs : Array = tile["glyphs"]
					var row : Array = glyphs[ly] if ly < glyphs.size() else []
					if lx < row.size():
						var cell : String = row[lx]
						if cell == "":
							ch = " " if sx == 0 else ""
						elif sx == screen.x - 1 && lx + 1 < row.size() && row[lx + 1] == "":
							ch = " "
						else:
							ch = cell
							var colors : Array = tile["colors"]
							if ly < colors.size() && lx < colors[ly].size():
								color = colors[ly][lx]
			Terminal.set_cell(sx, sy, ch, color)

func generatePlayerPosition(data:Dictionary):
	data.set("posX",randi_range(-500,500))
	data.set("posY",randi_range(-500,500))
	data.set("posZ",0)
	data.set("posW",0)
	SaveDirector.save_character(data,playerFileName)
	return

func generatePlayerFloats(data:Dictionary):
	var width = worldMeta.get("width")
	var height = worldMeta.get("height")
	data.set("floatX",randf_range(width / 10 * 4,width / 10 * 6))
	data.set("floatY",randf_range(height / 10 * 4,height / 10 * 6))
	SaveDirector.save_character(data,playerFileName)
	return
