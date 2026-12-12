extends Node2D
class_name Player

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
var currentDirection : float = 0

const DIRECTION_MIN_CHECK = 0.1
const DIRECTION_VERTICAL_CHECK = 0.4

func _ready() -> void: 
	add_to_group("Player")
	position.x = playerData.get("floatX")
	position.y = playerData.get("floatY")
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

func run(delta : float) -> void:
	var input := Input.get_vector("Left", "Right", "Up", "Down")
	var dir := input.rotated(Vector2.UP.angle_to(cameraUp))
	var rate := acceleration if dir != Vector2.ZERO else deceleration
	velocity = velocity.move_toward(dir * speed, rate * delta)
	position += velocity * delta
	position.x = clamp(position.x,0,maxX)
	position.y = clamp(position.y,0,maxY)
	
	var screenVelocity := velocity.rotated(-Vector2.UP.angle_to(cameraUp))
	if absf(screenVelocity.x) > DIRECTION_MIN_CHECK:
		currentDirection = 1 if screenVelocity.x > 0 else -1
	skelentity.flipped = currentDirection == -1
	
	if screenVelocity.length() > DIRECTION_MIN_CHECK:
		if screenVelocity.y > DIRECTION_VERTICAL_CHECK:
			skelentity.play("Armature|Walk Down",.1,2.5)
		elif screenVelocity.y < -DIRECTION_VERTICAL_CHECK:
			skelentity.play("Armature|Walk Up",.1,2.5)
		else:
			skelentity.play("Armature|Walk",.1,2.5)
	else:
		skelentity.play("Armature|Idle",.5,1)


func save():
	playerData.set("floatX",position.x)
	playerData.set("floatY",position.y)
	playerData.set("velocityX",velocity.x)
	playerData.set("velocityY",velocity.y)
	SaveDirector.save_character(playerData,playerFileName)
	
func _exit_tree() -> void:
	save()
