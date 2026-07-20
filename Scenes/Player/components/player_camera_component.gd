extends Node
class_name PlayerCameraComponent

var player: CharacterBody3D
var stats: PlayerStats
var camera_mount: SpringArm3D

var min_pitch_rad: float
var max_pitch_rad: float

func initialize(p_player: CharacterBody3D, p_stats: PlayerStats, p_mount: SpringArm3D) -> void:
	player = p_player
	stats = p_stats
	camera_mount = p_mount
	
	camera_mount.top_level = true
	camera_mount.spring_length = stats.normal_dist
	
	min_pitch_rad = deg_to_rad(stats.min_pitch)
	max_pitch_rad = deg_to_rad(stats.max_pitch)

func handle_mouse_look(event: InputEventMouseMotion) -> void:
	camera_mount.rotation.y -= event.relative.x * stats.mouse_sensitivity
	camera_mount.rotation.x -= event.relative.y * stats.mouse_sensitivity
	camera_mount.rotation.x = clamp(camera_mount.rotation.x, min_pitch_rad, max_pitch_rad)

func handle_zoom_scroll(event: InputEventMouseButton) -> void:
	if event.button_index == MOUSE_BUTTON_WHEEL_UP:
		camera_mount.spring_length -= stats.zoom_step
	elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		camera_mount.spring_length += stats.zoom_step
	camera_mount.spring_length = clamp(camera_mount.spring_length, stats.min_zoom, stats.max_zoom)

func update_camera_position() -> void:
	camera_mount.position = player.position + Vector3(0, 1.5, 0)

func update_camera_zoom(is_locked_on: bool) -> void:
	if not stats.enable_auto_zoom: return
	
	var target = stats.normal_dist
	if is_locked_on:
		target = 3.0 # lock-on distance
		
	var tween = create_tween()
	tween.tween_property(camera_mount, "spring_length", target, 0.2)
