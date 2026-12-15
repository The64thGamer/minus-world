extends Node
class_name Game_Director

const TILE_SIZE := Vector2i(10, 5)
const TILE_INNER := 5
const TILE_BYTES := 6
const MACRO_ZOOM := 0.4

var playerFileName :String
var worldFilename :String
var goodToGo = false
var camera : TermCam
var player : Player
var worldMeta
var worldBin : PackedByteArray
var tileCache = {}
var paused = false
static var entities : Array[Skelentity] = []

static func addEntity(entity: Skelentity) -> void:
	if !entities.has(entity):
		entities.append(entity)

static func removeEntity(entity: Skelentity) -> void:
	entities.erase(entity)

func startGame() -> bool:
	if playerFileName == "":
		return false
	var playerData = SaveDirector.get_character(playerFileName)
	if playerData == null:
		return false
	if !playerData.has("posX") ||!playerData.has("posY") || !playerData.has("posZ") || !playerData.has("posW"):
		generatePlayerPosition(playerData)
		playerData = SaveDirector.get_character(playerFileName)
	
	worldFilename = str(playerData.get("posX") as int)+"_"+str(playerData.get("posY") as int)+"_"+str(playerData.get("posZ") as int)+"_"+str(playerData.get("posW") as int)
	worldMeta = SaveDirector.get_world(worldFilename)

	if worldMeta == null || playerData.get("name","") == "DEBUG":
		WorldGenerator.create_world(playerData.get("posX") as int,playerData.get("posY") as int,playerData.get("posZ") as int,playerData.get("posW") as int)
		worldMeta = SaveDirector.get_world(worldFilename)
		if worldMeta == null:
			return false
	
	worldBin = SaveDirector.get_world_bin(worldFilename)
	if worldBin.size() != int(worldMeta["width"]) * int(worldMeta["height"]) * TILE_BYTES:
		return false
	
	if !playerData.has("floatX") ||!playerData.has("floatY"):
		generatePlayerFloats(playerData)
		playerData = SaveDirector.get_character(playerFileName)
	
	camera = TermCam.new()
	add_child(camera)
	player = Player.new()
	player.gameDirector = self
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
	
	player.run(delta)
	camera.run(delta)
	renderTiles()
	renderEntities()
	player.renderPlayerUI(delta)
	Terminal.render()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("Pause"):
		paused = !paused
		get_tree().quit()
	if event.is_action_pressed("Screenshot"):
		Terminal.screenshot()

func renderEntities():
	entities.sort_custom(func(a, b): return a.global_position.rotated(-camera.rotation).y < b.global_position.rotated(-camera.rotation).y)
	for entity in entities:
		entity.render(camera)

func loadSprite(face:Dictionary) -> Array:
	var points := []
	var glyphs : String = face.get("glyphs", "")
	var colors : String = face.get("colors", "")
	var palette : Array = face.get("palette", [])
	var fill : bool = face.get("fill", false)
	for q in 4:
		var rotated := []
		for i in glyphs.length():
			var ch := glyphs[i]
			if ch == " ":
				continue
			var c := i % TILE_INNER
			var r := i / TILE_INNER
			var wide := ch.unicode_at(0) >= 0x2E80
			var color := Color.WHITE
			if i < colors.length():
				color = Color.from_string(str(palette[colors[i].to_int()]), Color.WHITE)
			for spot in [[c, r], [TILE_INNER - 1 - r, c], [TILE_INNER - 1 - c, TILE_INNER - 1 - r], [r, TILE_INNER - 1 - c]]:
				var col : int = spot[0]
				var row : int = spot[1]
				if q == 0:
					col = c
					row = r
				elif q == 1:
					col = TILE_INNER - 1 - r
					row = c
				elif q == 2:
					col = TILE_INNER - 1 - c
					row = TILE_INNER - 1 - r
				else:
					col = r
					row = TILE_INNER - 1 - c
				var x := col * 2
				var offset := Vector2(x + 0.5, row + 0.5) / Vector2(TILE_SIZE) - Vector2(0.5, 0.5)
				rotated.append([offset, ch, color, wide])
				if !wide && fill:
					rotated.append([offset + Vector2(1, 0) / Vector2(TILE_SIZE.x, 1), ch, color, false])
		points.append(rotated)
	return points
	
func getTile(id:int) -> Dictionary:
	if tileCache.has(id):
		return tileCache[id]
	var data := {}
	var path := "res://assets/tiles/%d.json" % id
	if FileAccess.file_exists(path):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
		if parsed is Dictionary:
			data = parsed
	tileCache[id] = data
	return data

func getTileSprite(id:int) -> Dictionary:
	var tile := getTile(id)
	if tile.has("glyphs") && !tile.has("faces"):
		var glyph : String = tile.get("macro_glyph", " ")
		var color := Color.WHITE
		var palette : Array = tile.get("palette", [])
		if palette.size() > 0:
			color = Color.from_string(str(palette[0]), Color.WHITE)
		var macro := [[Vector2.ZERO, glyph, color, glyph.unicode_at(0) >= 0x2E80]]
		tile.set("faces", loadSprite(tile))
		tile.set("macro", macro)
	return tile

func isTileFull(x:int, y:int) -> bool:
	var width := int(worldMeta["width"])
	var height := int(worldMeta["height"])
	if x < 0 || y < 0 || x >= width || y >= height:
		return false
	return getTile(worldBin.decode_u16((y * width + x) * TILE_BYTES)).get("collision", "") == "full"

func renderTiles():
	if camera.zoom <= MACRO_ZOOM:
		renderMacro()
		return
	var width := int(worldMeta["width"])
	var height := int(worldMeta["height"])
	var screen := Vector2i(Terminal.buffer_width, Terminal.buffer_height)
	var half := Vector2(screen / 2)
	var tileCells := Vector2(TILE_SIZE) * camera.zoom
	var view := (camera.position.rotated(-camera.rotation) * tileCells).floor() / tileCells
	var quadrant := roundi(camera.rotation / (PI / 2.0))
	var residual := angle_difference(quadrant * PI / 2.0, camera.rotation)
	var face := posmod(quadrant, 4)
	var reach := ceili((Vector2(screen) / 2.0 / tileCells).length()) + 1
	var center := Vector2i(camera.position.floor())
	
	var points := []
	points.resize(screen.x * screen.y)
	var best := PackedFloat32Array()
	best.resize(screen.x * screen.y)
	best.fill(INF)
	
	for ty in range(maxi(0, center.y - reach), mini(height, center.y + reach + 1)):
		for tx in range(maxi(0, center.x - reach), mini(width, center.x + reach + 1)):
			var rel := (Vector2(tx, ty) + Vector2(0.5, 0.5)).rotated(-camera.rotation) - view
			var tilePos := (rel * tileCells).abs()
			if tilePos.x > half.x + tileCells.x || tilePos.y > half.y + tileCells.y:
				continue
			var tile := getTileSprite(worldBin.decode_u16((ty * width + tx) * TILE_BYTES))
			if !tile.has("faces"):
				continue
			var layer : Array = tile["faces"][face]
			for point in layer:
				if point[1] == " ":
					continue
				var offset : Vector2 = point[0]
				var pos := half + (rel + offset.rotated(-residual)) * tileCells
				var cell := Vector2i((pos + Vector2(0.01, 0.01)).floor())
				if cell.x < 0 || cell.y < 0 || cell.x >= screen.x || cell.y >= screen.y:
					continue
				var index := cell.y * screen.x + cell.x
				var dist := ((pos - Vector2(cell) - Vector2(0.5, 0.5)) * Vector2(1, 2)).length_squared()
				if dist < best[index]:
					best[index] = dist
					points[index] = point
	
	for sy in screen.y:
		var sx := 0
		while sx < screen.x:
			var point = points[sy * screen.x + sx]
			if point == null || (point[3] && sx == screen.x - 1):
				Terminal.set_cell(sx, sy, " ", Color.WHITE)
			else:
				Terminal.set_cell(sx, sy, point[1], point[2])
				if point[3]:
					sx += 1
					Terminal.set_cell(sx, sy, "", point[2])
			sx += 1
			
func renderMacro():
	var width := int(worldMeta["width"])
	var height := int(worldMeta["height"])
	var screen := Vector2i(Terminal.buffer_width, Terminal.buffer_height)
	var tileCells := Vector2(TILE_SIZE) * camera.zoom
	var view := (camera.position.rotated(-camera.rotation) * tileCells).floor() / tileCells
	var stepX := Vector2.RIGHT.rotated(-camera.rotation) * tileCells
	var stepY := Vector2.DOWN.rotated(-camera.rotation) * tileCells
	var origin := Vector2(screen / 2) - view * tileCells + (stepX + stepY) / 2.0 + Vector2(0.01, 0.01)
	
	var halfTiles := Vector2(screen) / 2.0 / tileCells
	var c := absf(cos(camera.rotation))
	var s := absf(sin(camera.rotation))
	var extent := Vector2(c * halfTiles.x + s * halfTiles.y, s * halfTiles.x + c * halfTiles.y) + Vector2(2, 2)
	var limit := Vector2i(width, height)
	var skip := maxi(1, floori(1.0 / tileCells.x))
	var first := Vector2i((camera.position - extent).floor()).clamp(Vector2i.ZERO, limit) / skip * skip
	var last := Vector2i((camera.position + extent).ceil()).clamp(Vector2i.ZERO, limit)
	
	var ids := PackedInt32Array()
	ids.resize(screen.x * screen.y)
	ids.fill(-1)
	
	for ty in range(first.y, last.y, skip):
		var pos := origin + stepX * first.x + stepY * ty
		var byte := (ty * width + first.x) * TILE_BYTES
		for tx in range(first.x, last.x, skip):
			var x := floori(pos.x)
			var y := floori(pos.y)
			if x >= 0 && y >= 0 && x < screen.x && y < screen.y:
				ids[y * screen.x + x] = worldBin.decode_u16(byte)
			pos += stepX * skip
			byte += TILE_BYTES * skip
	
	for sy in screen.y:
		var sx := 0
		while sx < screen.x:
			var id := ids[sy * screen.x + sx]
			var tile := getTileSprite(id) if id >= 0 else {}
			if !tile.has("macro"):
				Terminal.set_cell(sx, sy, " ", Color.WHITE)
			else:
				var point : Array = tile["macro"][0]
				if point[3] && sx == screen.x - 1:
					Terminal.set_cell(sx, sy, " ", Color.WHITE)
				else:
					Terminal.set_cell(sx, sy, point[1], point[2])
					if point[3]:
						sx += 1
						Terminal.set_cell(sx, sy, "", point[2])
			sx += 1
			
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
	var attempts := 0
	var floatX := randf_range(width / 10 * 4, width / 10 * 6)
	var floatY := randf_range(height / 10 * 4, height / 10 * 6)
	while (isTileFull(int(floatX), int(floatY)) || worldBin.decode_u16((int(floatY) * width + int(floatX)) * TILE_BYTES) == 6) && attempts < 100:
		floatX = randf_range(width / 10 * 4, width / 10 * 6)
		floatY = randf_range(height / 10 * 4, height / 10 * 6)
		attempts += 1
	data.set("floatX",floatX)
	data.set("floatY",floatY)
	SaveDirector.save_character(data,playerFileName)
	return


func mineTile(x: int, y: int) -> bool:
	var width := int(worldMeta["width"])
	var height := int(worldMeta["height"])
	if x < 0 || y < 0 || x >= width || y >= height:
		return false
	if worldBin.decode_u16((y * width + x) * TILE_BYTES) == 6:
		return false
	worldBin.encode_u16((y * width + x) * TILE_BYTES, 6)
	AudioDirector.playSound(AudioDirector.SoundType.mine)
	return true

func _exit_tree() -> void:
	Terminal.clear()
	save()

func save():
	SaveDirector.save_world(worldBin,worldFilename)
