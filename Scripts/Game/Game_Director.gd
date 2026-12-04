extends Node
class_name Game_Director

var playerFileName :String
var playerData:Dictionary
var goodToGo = false
var camera : TermCam
var player : Player
var worldMeta : Dictionary
var worldBin : PackedByteArray

func startGame() -> bool:
	if playerFileName == "":
		return false
	playerData = SaveDirector.get_character(playerFileName)
	if playerData == null:
		return false
	if !playerData.has("posX") ||!playerData.has("posY") || !playerData.has("posZ") || !playerData.has("posW"):
		generatePlayerPosition()
		playerData = SaveDirector.get_character(playerFileName)
	
	var filename = str(playerData.get("posX") as int)+"_"+str(playerData.get("posY") as int)+"_"+str(playerData.get("posZ") as int)+"_"+str(playerData.get("posW") as int)
	worldMeta = SaveDirector.get_world(filename)
	
	if worldMeta == null:
		print(filename)
		WorldGenerator.create_world(playerData.get("posX") as int,playerData.get("posY") as int,playerData.get("posZ") as int,playerData.get("posW") as int)
		worldMeta = SaveDirector.get_world(filename)
		if worldMeta == null:
			return false
			
	camera = TermCam.new()
	add_child(camera)
	player = Player.new()
	add_child(player)
	
	goodToGo = true
	return true

func _process(delta: float) -> void:
	if !goodToGo:
		return
	
	renderTiles()
	Terminal.render()
	
func renderTiles():
	

func generatePlayerPosition():
	playerData.set("posX",randi_range(-500,500))
	playerData.set("posY",randi_range(-500,500))
	playerData.set("posZ",0)
	playerData.set("posW",0)
	SaveDirector.save_character(playerData,playerFileName)
	return
