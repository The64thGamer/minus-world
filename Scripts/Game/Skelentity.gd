extends Node2D
class_name Skelentity

const LINE_GLYPHS = ["─", "╲", "│", "╱"]
var debugBones = false
var skipLinks : PackedStringArray = []
var modelPath : String
var flipped = false
var modelScale = Vector3.ONE
var yaw : float = 0.0
var jointColor = Color(1.0, 0.917, 0.0, 1.0)
var lineColor = Color.GRAY
var skeleton : Skeleton3D
var animPlayer : AnimationPlayer
var restOrigin = Vector3.ZERO
var restHeight : float = 1.0
var boneNames : Dictionary
var boneLines : Dictionary
var eraseNeighbors = true


func _enter_tree() -> void:
	Game_Director.addEntity(self)

func _exit_tree() -> void:
	Game_Director.removeEntity(self)

func _ready() -> void:
	var scene = load(modelPath) as PackedScene
	if scene == null:
		push_error("Could not load model: " + modelPath)
		return
	var model = scene.instantiate()
	add_child(model)
	if model is Node3D:
		model.hide()
	var found = model.find_children("*", "Skeleton3D", true, false)
	if found.is_empty() || found[0].get_bone_count() == 0:
		push_error("No skeleton in model: " + modelPath)
		return
	skeleton = found[0]
	animPlayer = _findAnimPlayer(model)
	measure()
	playFirst()

func _findAnimPlayer(model: Node) -> AnimationPlayer:
	var players = model.find_children("*", "AnimationPlayer", true, false)
	return players[0] if not players.is_empty() else null

func playFirst() -> void:
	if animPlayer == null:
		return
	for animName in animPlayer.get_animation_list():
		if animName != "RESET":
			play(animName)
			return

func play(animName: String, blend: float = 0.0, speed: float = 1.0) -> bool:
	if animPlayer == null or not animPlayer.has_animation(animName):
		push_error("No animation '%s' in %s" % [animName, modelPath])
		return false
	var anim = animPlayer.get_animation(animName)
	anim.loop_mode = Animation.LOOP_LINEAR
	animPlayer.speed_scale = speed
	if blend > 0.0:
		animPlayer.play(animName, blend)
	else:
		animPlayer.play(animName)
	return true

func playOnce(animName: String, fallback: String = "", blend: float = 0.0, speed: float = 1.0) -> bool:
	if not play(animName, blend, speed):
		return false
	if animPlayer.has_animation(animName):
		var anim = animPlayer.get_animation(animName)
		anim.loop_mode = Animation.LOOP_NONE
	if not fallback.is_empty():
		animPlayer.animation_finished.connect(func(): play(fallback, blend), CONNECT_ONE_SHOT)
	return true

func measure() -> void:
	var bounds = AABB(skeleton.global_transform * skeleton.get_bone_global_rest(0).origin, Vector3.ZERO)
	for i in skeleton.get_bone_count():
		bounds = bounds.expand(skeleton.global_transform * skeleton.get_bone_global_rest(i).origin)
	restOrigin = Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z)
	restHeight = maxf(bounds.size.y, 0.001)

func render(camera: TermCam) -> void:
	if skeleton == null:
		return
	var tileCells := Vector2(Game_Director.TILE_SIZE) * camera.zoom
	var cells = tileCells / restHeight
	var half = Vector2(Vector2i(Terminal.buffer_width, Terminal.buffer_height) / 2)
	var camCell = (camera.position.rotated(-camera.rotation) * tileCells).floor()
	var entityCell = (global_position.rotated(-camera.rotation) * tileCells).floor()
	var anchor = half + entityCell - camCell

	var joints = []
	for i in skeleton.get_bone_count():
		var point = ((skeleton.global_transform * skeleton.get_bone_global_pose(i).origin - restOrigin) * modelScale).rotated(Vector3.UP, yaw)
		if flipped:
			point.x = -point.x
		var offset = (Vector2(point.x, -point.y) * cells).floor()
		joints.append([Vector2i(anchor + offset), point.z, i])

	var lines := []
	for i in joints.size():
		var parent = skeleton.get_bone_parent(i)
		if parent < 0:
			continue
		var boneName = skeleton.get_bone_name(i)
		if skipLinks.has(boneName):
			continue
		var lineGlyphs = boneLines.get(boneName)
		if lineGlyphs == null && debugBones:
			lineGlyphs = LINE_GLYPHS
		if lineGlyphs != null && !lineGlyphs.is_empty():
			lines.append([joints[parent][0], joints[i][0], (joints[parent][1] + joints[i][1]) / 2.0, lineGlyphs])

	lines.sort_custom(func(a, b): return a[2] < b[2])

	var texts := []
	var minCell := Vector2i(999999, 999999)
	var maxCell := Vector2i(-999999, -999999)
	for joint in joints:
		var boneName = skeleton.get_bone_name(joint[2])
		var text = boneNames.get(boneName)
		if text == null:
			if !debugBones:
				continue
			text = boneName
		var start : int = joint[0].x - text.length() / 2
		texts.append([start, start + text.length() - 1, joint[0].y, text])
		minCell.x = mini(minCell.x, start)
		minCell.y = mini(minCell.y, joint[0].y)
		maxCell.x = maxi(maxCell.x, start + text.length() - 1)
		maxCell.y = maxi(maxCell.y, joint[0].y)

	if eraseNeighbors && !texts.is_empty():
		var size = maxCell - minCell + Vector2i.ONE
		if size.x > 3 || size.y > 3:
			for rect in texts:
				clearRing(rect[0], rect[1], rect[2])

	for line in lines:
		drawLine(line[0], line[1], line[3])

	for rect in texts:
		for i in rect[3].length():
			Terminal.set_cell(rect[0] + i, rect[2], rect[3][i], jointColor)


func clearRing(x1: int, x2: int, y: int) -> void:
	for cx in range(x1 - 1, x2 + 2):
		for cy in range(y - 1, y + 2):
			Terminal.set_cell(cx, cy, " ", Color.WHITE)

func setBoneName(boneName: String, text: String) -> void:
	boneNames[boneName] = text

func setBoneLine(boneName: String, lines: PackedStringArray = ["─", "╲", "│", "╱"]) -> void:
	boneLines[boneName] = lines

func drawLine(from: Vector2i, to: Vector2i, glyphs: PackedStringArray) -> void:
	var delta = to - from
	var steps = maxi(absi(delta.x), absi(delta.y))
	if steps == 0:
		return
	var glyph = glyphs[posmod(roundi(Vector2(delta.x, delta.y * 2).angle() / (PI / 4.0)), 4)]
	for i in range(1, steps + 1):
		var cell = Vector2i(from.x + delta.x * i / steps, from.y + delta.y * i / steps)
		Terminal.set_cell(cell.x, cell.y, glyph, lineColor)
