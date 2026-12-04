extends Node2D
class_name Player

@export var speed : float = 200.0

func _ready() -> void:
	add_to_group("Player")

func _process(delta : float) -> void:
	var direction := Input.get_vector("Left", "Right", "Up", "Down")
	position += direction * speed * delta
