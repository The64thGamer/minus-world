extends Node2D
class_name Player

var gameDirector : Game_Director
var playerData : Dictionary
var playerFileName : String
var speed : float = 2.5
var acceleration : float = 40.0
var deceleration : float = 60.0
var velocity := Vector2.ZERO
var cameraUp := Vector2.UP 
var maxX : int = 5
var maxY : int = 5
var skelentity : Skelentity
var currentDirection : playerDirection = playerDirection.down
var health = 2
var maxHealth = 3
var startingNoInputTimer = 0.5
var currentJoystick = Vector2.ZERO
var cursorColorTimer = 0.0

const MINING_DISTANCE = 3.0
const PLAYER_SIZE = 1.25
const DIRECTION_MIN_CHECK = 0.1
const PLAYER_CENTER_OFFSET = 0.8
const CURSOR_COLOR_LUMINANCE = 0.75

enum playerDirection{
	up,
	down,
	left,
	right
}

func _ready() -> void: 
	add_to_group("Player")
	global_position.x = playerData.get("floatX",0.0)
	global_position.y = playerData.get("floatY",0.0)
	velocity.x = playerData.get("velocityX",0.0)
	velocity.y = playerData.get("velocityY",0.0)
	skelentity = Skelentity.new()
	skelentity.modelPath = "res://assets/models/player.fbx"
	skelentity.modelScale = Vector3(PLAYER_SIZE, PLAYER_SIZE, PLAYER_SIZE)
	skelentity.setBoneName("spine","人")
	skelentity.setBoneName("head_end","@")
	skelentity.setBoneName("hand_r_end","o")
	skelentity.setBoneName("hand_l_end","o")
	skelentity.setBoneName("foot_r_end","⌢")
	skelentity.setBoneName("foot_l_end","⌢")
	skelentity.setBoneLine("hand_r")
	skelentity.setBoneLine("hand_l")
	skelentity.setBoneLine("hand_r_end")
	skelentity.setBoneLine("hand_l_end")
	skelentity.setBoneLine("foot_r")
	skelentity.setBoneLine("foot_l")
	skelentity.setBoneLine("foot_r_end")
	skelentity.setBoneLine("foot_l_end")
	skelentity.debugBones = false
	add_child(skelentity)

func renderPlayerUI(delta:float):
	var heartWidth := 2
	var border := "─"
	var startX = Terminal.term_width - maxHealth * heartWidth - 2
	var endX = startX + maxHealth * heartWidth + 1
	var borderColor := Color(1.0, 0.747, 0.05, 1.0)
	var darkHeart := Color(0.263, 0.024, 0.055, 1.0)
	var brightHeart := Color(1.0, 0.25, 0.45, 1.0)
	var top := "┌" + border.repeat(maxHealth * heartWidth) + "┐"
	var bottom := "└" + border.repeat(maxHealth * heartWidth) + "┘"
	var empty := "❤️ ".repeat(maxHealth)
	var fill := "❤️ ".repeat(health)
	renderText(0, top, startX, borderColor)
	renderText(1, "│", startX, borderColor)
	renderText(1, empty, startX + 1, darkHeart)
	renderText(1, fill, startX + 1, brightHeart)
	renderText(1, "│", endX, borderColor)
	renderText(2, bottom, startX, borderColor)
	renderText(0, "FPS: %d" % Engine.get_frames_per_second())
	cursorColorTimer = fmod(cursorColorTimer + delta * 0.5, 1.0)
	var color =  Color.from_ok_hsl(cursorColorTimer, 1.0, CURSOR_COLOR_LUMINANCE)
	var cursorIcon = "+"
	if cursorPosition().distance_to(global_position) >= MINING_DISTANCE:
		color = Color.WHITE
		cursorIcon = "x"
	if Terminal.mouse_cell.x >= 0:
		Terminal.set_cell(Terminal.mouse_cell.x, Terminal.mouse_cell.y, cursorIcon,color)

func renderText(row: int, text: String, x := 0, color := Color(1.0, 1.0, 1.0, 1.0)):
	var col := x
	for i in text.length():
		if text.unicode_at(i) == 0xFE0F:
			continue
		Terminal.set_cell(col, row, text[i], color)
		col += 1

func run(delta : float) -> void:
	var screenVelocity = velocity.rotated(-Vector2.UP.angle_to(cameraUp))
	if startingNoInputTimer > 0:
		startingNoInputTimer -= delta
	else:
		runInput(delta)
	
	var dir = currentJoystick.rotated(Vector2.UP.angle_to(cameraUp))
	var rate = acceleration if dir != Vector2.ZERO else deceleration
	velocity = velocity.move_toward(dir * speed, rate * delta)
	position += velocity * delta
	position.x = clamp(position.x,0,maxX)
	position.y = clamp(position.y,0,maxY)
	
	
	if screenVelocity.length() > DIRECTION_MIN_CHECK:
		var sector = int(wrapf(rad_to_deg(screenVelocity.angle()) + 45.0, 0.0, 360.0) / 90.0)
		currentDirection = [playerDirection.right, playerDirection.down, playerDirection.left, playerDirection.up][sector]
	skelentity.flipped = currentDirection == playerDirection.left

	if screenVelocity.length() > DIRECTION_MIN_CHECK:
		match currentDirection:
			playerDirection.up:
				skelentity.play("Armature|Walk Up",.1,2.5)
			playerDirection.down:
				skelentity.play("Armature|Walk Down",.1,2.5)
			playerDirection.left:
				skelentity.play("Armature|Walk",.1,2.5)
			playerDirection.right:
				skelentity.play("Armature|Walk",.1,2.5)
	else:
		skelentity.play("Armature|Idle",.5,1)
	
func cursorPosition() -> Vector2:
	var cam = gameDirector.camera
	var screen := Vector2i(Terminal.buffer_width, Terminal.buffer_height)
	var half := Vector2(screen / 2)
	var tileCells = Vector2(Game_Director.TILE_SIZE) * cam.zoom
	if tileCells.x < 1 || tileCells.y < 1:
		return Vector2i(-1, -1)
	var view = (cam.position.rotated(-cam.rotation) * tileCells).floor() / tileCells
	var rel = (Vector2(Terminal.mouse_cell) + Vector2(0.5, 0.5) - half) / tileCells + view
	return rel.rotated(cam.rotation)

func runInput(delta: float):
	currentJoystick = Input.get_vector("Left", "Right", "Up", "Down")
	if Input.is_action_just_pressed("Action"):
		var pos = cursorPosition()
		var posFloor = pos.floor()
		if posFloor.x >= 0 && posFloor.y >= 0 && pos.distance_to(global_position) < MINING_DISTANCE:
			gameDirector.mineTile(posFloor.x, posFloor.y)

func save():
	playerData.set("floatX",global_position.x)
	playerData.set("floatY",global_position.y)
	playerData.set("velocityX",velocity.x)
	playerData.set("velocityY",velocity.y)
	SaveDirector.save_character(playerData,playerFileName)
	
func _exit_tree() -> void:
	save()
