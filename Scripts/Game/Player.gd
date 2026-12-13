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

const DIRECTION_MIN_CHECK = 0.1
const PLAYER_CENTER_OFFSET = 0.8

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
	skelentity.modelScale = Vector3(1.0, 1.0, 1.0)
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

func renderHealth():
	var heartWidth := 2
	var border = Color(0.35, 0.1, 0.15, 1.0)
	var startX = Terminal.term_width - maxHealth * heartWidth - 2
	var endX = startX + maxHealth * heartWidth + 1
	Terminal.set_cell(startX, 0, "┌", border)
	Terminal.set_cell(endX, 0, "┐", border)
	Terminal.set_cell(startX, 2, "└", border)
	Terminal.set_cell(endX, 2, "┘", border)
	for i in maxHealth * heartWidth:
		Terminal.set_cell(startX + 1 + i, 0, "─", border)
		Terminal.set_cell(startX + 1 + i, 2, "─", border)
	Terminal.set_cell(startX, 1, "│", border)
	Terminal.set_cell(endX, 1, "│", border)
	for i in maxHealth:
		var x = startX + 1 + i * heartWidth
		var color = Color(1.0, 0.25, 0.45, 1.0) if i < health else Color(0.263, 0.024, 0.055, 1.0)
		Terminal.set_cell(x, 1, "❤️", color)
		Terminal.set_cell(x + 1, 1, " ", color)

func run(delta : float) -> void:
	var input := Input.get_vector("Left", "Right", "Up", "Down")
	var dir := input.rotated(Vector2.UP.angle_to(cameraUp))
	var rate := acceleration if dir != Vector2.ZERO else deceleration
	velocity = velocity.move_toward(dir * speed, rate * delta)
	position += velocity * delta
	position.x = clamp(position.x,0,maxX)
	position.y = clamp(position.y,0,maxY)
	
	var screenVelocity := velocity.rotated(-Vector2.UP.angle_to(cameraUp))
	if screenVelocity.length() > DIRECTION_MIN_CHECK:
		var sector := int(wrapf(rad_to_deg(screenVelocity.angle()) + 45.0, 0.0, 360.0) / 90.0)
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
	
	if Input.is_action_just_pressed("Action"):
		var offset = Vector2.ZERO
		if screenVelocity.length() > DIRECTION_MIN_CHECK:
			match currentDirection:
				playerDirection.up: offset = Vector2.UP
				playerDirection.down: offset = Vector2.DOWN
				playerDirection.left: offset = Vector2.LEFT
				playerDirection.right: offset = Vector2.RIGHT
		offset.y -= PLAYER_CENTER_OFFSET		
		var tile = (global_position + offset.rotated(Vector2.UP.angle_to(cameraUp)) - Vector2(0.5, 0.5)).round()
		gameDirector.mineTile(tile.x, tile.y)


func save():
	playerData.set("floatX",global_position.x)
	playerData.set("floatY",global_position.y)
	playerData.set("velocityX",velocity.x)
	playerData.set("velocityY",velocity.y)
	SaveDirector.save_character(playerData,playerFileName)
	
func _exit_tree() -> void:
	save()
