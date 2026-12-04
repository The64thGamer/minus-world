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
	if !goodToGo:
		return
	
	renderTiles()
	renderText(0, "Player: %.2f, %.2f" % [player.position.x, player.position.y])
	renderText(1, "Camera: %.2f, %.2f" % [camera.position.x, camera.position.y])
	Terminal.render()

func renderText(row: int, text: String):
	for i in text.length():
		Terminal.set_cell(i, row, text[i])
	
func renderTiles():
	var width := int(worldMeta["width"])
	var height := int(worldMeta["height"])
	var screen := Vector2i(Terminal.buffer_width, Terminal.buffer_height)
	var origin := Vector2i((camera.position * Vector2(TILE_SIZE)).floor()) - screen / 2
	
	for sy in screen.y:
		var ty := floori(float(origin.y + sy) / TILE_SIZE.y)
		if ty < 0 or ty >= height:
			continue
		for sx in screen.x:
			var tx := floori(float(origin.x + sx) / TILE_SIZE.x)
			if tx < 0 or tx >= width:
				continue
			var tile := worldBin.decode_u16((ty * width + tx) * TILE_BYTES)
			Terminal.set_cell(sx, sy, "=" if tile == 1 else ".")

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
