extends Node2D
class_name TermCam

var player : Player

func _ready() -> void:
	add_to_group("Camera")

func _process(_delta: float) -> void:
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("Player") as Player
		if player == null:
			return
	global_position = player.global_position
