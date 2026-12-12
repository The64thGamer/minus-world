extends Node2D
class_name TermCam

const ROTATION_STEP := PI / 2.0
const SNAP_THRESHOLD := 0.1
const ROTATION_SPEED := 10.0
const ZOOM_SNAP_PERCENT := 0.01
const PLAYER_OFFSET = 0.8
const ZOOM_LEVELS: Array[float] = [.001,.01,.4,1.0,3.0,10.0,50.0,100.0]
const ZOOM_SPEED := 10.0

var zoom : float = 1.0
var zoom_snap := 0.0
var previous_zoom_level := 3
var previous_zoom_value := 1.0

var player : Player
var target_angle : float = 0.0
var zoom_level : int = 3


func _ready() -> void:
	add_to_group("Camera")
	target_angle = rotation
	zoom = ZOOM_LEVELS[zoom_level]


func _input(event: InputEvent) -> void:
	if Input.is_action_just_pressed("Camera Left"):
		target_angle = wrapf(target_angle - ROTATION_STEP, -PI, PI)

	if Input.is_action_just_pressed("Camera Right"):
		target_angle = wrapf(target_angle + ROTATION_STEP, -PI, PI)

	if Input.is_action_just_pressed("Camera Zoom In"):
		_set_zoom_level(zoom_level + 1)

	if Input.is_action_just_pressed("Camera Zoom Out"):
		_set_zoom_level(zoom_level - 1)


func _set_zoom_level(index: int) -> void:
	var next := clampi(index, 0, ZOOM_LEVELS.size() - 1)
	if next == zoom_level:
		return
	previous_zoom_level = zoom_level
	previous_zoom_value = ZOOM_LEVELS[zoom_level]
	zoom_level = next
	var gap := absf(previous_zoom_value - ZOOM_LEVELS[next])
	zoom_snap = gap * ZOOM_SNAP_PERCENT


func _update_zoom(delta: float) -> void:
	var target := ZOOM_LEVELS[zoom_level]
	var weight := 1.0 - exp(-ZOOM_SPEED * delta)
	zoom = lerpf(zoom, target, weight)

	if absf(zoom - target) <= zoom_snap:
		zoom = target


func run(delta: float) -> void:
	_update_rotation(delta)
	_update_zoom(delta)
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("Player") as Player
		if player == null:
			return
	global_position = player.global_position + Vector2.UP.rotated(global_rotation) * PLAYER_OFFSET
	player.cameraUp = Vector2.UP.rotated(global_rotation)


func _update_rotation(delta: float) -> void:
	var weight := 1.0 - exp(-ROTATION_SPEED * delta)
	rotation = lerp_angle(rotation, target_angle, weight)

	if absf(angle_difference(rotation, target_angle)) <= SNAP_THRESHOLD:
		rotation = target_angle
