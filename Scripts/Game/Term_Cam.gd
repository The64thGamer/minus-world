extends Node2D
class_name TermCam

const ROTATION_STEP := PI / 2.0
const SNAP_THRESHOLD := 0.1
const ROTATION_SPEED := 10.0

const ZOOM_MIN := 0.001
const ZOOM_MAX := 20
const ZOOM_RATE := 3.0
const ZOOM_SNAP := 0.1

var zoom : float = 1.0
var zoom_direction : float = 0.0

var player : Player
var target_angle : float = 0.0
var zoom_level : int = 0


func _ready() -> void:
	add_to_group("Camera")
	target_angle = rotation

func _snap_zoom() -> void:
	if absf(zoom - 1.0) <= ZOOM_SNAP:
		zoom = 1.0

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("Camera Left"):
		target_angle = wrapf(target_angle - ROTATION_STEP, -PI, PI)

	if event.is_action_pressed("Camera Right"):
		target_angle = wrapf(target_angle + ROTATION_STEP, -PI, PI)

	if event.is_action_pressed("Camera Zoom In"):
		zoom_direction = 1.0

	if event.is_action_pressed("Camera Zoom Out"):
		zoom_direction = -1.0

	if event.is_action_released("Camera Zoom In") and zoom_direction > 0.0:
		zoom_direction = 0.0
		_snap_zoom()

	if event.is_action_released("Camera Zoom Out") and zoom_direction < 0.0:
		zoom_direction = 0.0
		_snap_zoom()

func _update_zoom(delta: float) -> void:
	zoom = clampf(zoom * pow(ZOOM_RATE, zoom_direction * delta), ZOOM_MIN, ZOOM_MAX)

func _process(delta: float) -> void:
	_update_rotation(delta)
	_update_zoom(delta)
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("Player") as Player
		if player == null:
			return
	global_position = player.global_position
	player.cameraUp = Vector2.UP.rotated(global_rotation)

func _update_rotation(delta: float) -> void:
	var weight := 1.0 - exp(-ROTATION_SPEED * delta)
	rotation = lerp_angle(rotation, target_angle, weight)

	if absf(angle_difference(rotation, target_angle)) <= SNAP_THRESHOLD:
		rotation = target_angle
