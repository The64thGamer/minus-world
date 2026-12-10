extends Node2D
class_name Player

var playerData : Dictionary
var playerFileName : String
var speed : float = 5.0
var acceleration : float = 40.0
var deceleration : float = 60.0
var velocity := Vector2.ZERO
var cameraUp := Vector2.UP 

var maxX : int = 5
var maxY : int = 5

func _ready() -> void: 
	add_to_group("Player")
	position.x = playerData.get("floatX")
	position.y = playerData.get("floatY")
	velocity.x = playerData.get("velocityX")
	velocity.y = playerData.get("velocityY")

func _process(delta : float) -> void:
	var input := Input.get_vector("Left", "Right", "Up", "Down")
	var direction := input.rotated(Vector2.UP.angle_to(cameraUp))
	var rate := acceleration if direction != Vector2.ZERO else deceleration
	velocity = velocity.move_toward(direction * speed, rate * delta)
	position += velocity * delta
	position.x = clamp(position.x,0,maxX)
	position.y = clamp(position.y,0,maxY)

func save():
	playerData.set("floatX",position.x)
	playerData.set("floatY",position.y)
	playerData.set("velocityX",velocity.x)
	playerData.set("velocityY",velocity.y)
	SaveDirector.save_character(playerData,playerFileName)
	
func _exit_tree() -> void:
	save()
