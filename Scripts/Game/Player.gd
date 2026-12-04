extends Node2D
class_name Player

var speed : float = 5.0
var acceleration : float = 40.0
var deceleration : float = 60.0
var velocity := Vector2.ZERO

var maxX : int = 5
var maxY : int = 5

func _ready() -> void:
	add_to_group("Player")

func _process(delta : float) -> void:
	var direction := Input.get_vector("Left", "Right", "Up", "Down")
	var rate := acceleration if direction != Vector2.ZERO else deceleration
	velocity = velocity.move_toward(direction * speed, rate * delta)
	position += velocity * delta
	position.x = clamp(position.x,0,maxX)
	position.y = clamp(position.y,0,maxY)
