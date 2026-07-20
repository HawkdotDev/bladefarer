extends Node
class_name PlayerMovementComponent

var player: CharacterBody3D
var stats: PlayerStats

var jump_velocity: float
var jump_gravity: float
var fall_gravity: float
var jump_count: int = 0

func initialize(p_player: CharacterBody3D, p_stats: PlayerStats) -> void:
	player = p_player
	stats = p_stats
	
	# Precalculate jump physics parameters
	jump_gravity = (2.0 * stats.jump_height) / (stats.jump_time_to_peak * stats.jump_time_to_peak)
	jump_velocity = jump_gravity * stats.jump_time_to_peak
	fall_gravity = jump_gravity * stats.fall_gravity_multiplier

func apply_gravity(delta: float) -> void:
	if player.is_on_floor():
		jump_count = 0
		player.velocity.y = 0.0
	else:
		var gravity_to_apply = jump_gravity if player.velocity.y > 0 else fall_gravity
		player.velocity.y -= gravity_to_apply * delta

func handle_jump(is_attacking: bool) -> void:
	if Input.is_action_just_pressed("ui_accept") and not is_attacking:
		if player.is_on_floor() or jump_count < stats.max_jumps:
			player.velocity.y = jump_velocity
			jump_count += 1

func calculate_horizontal_velocity(dir: Vector3, is_attacking: bool, delta: float) -> Vector3:
	var accel = stats.accel_ground if player.is_on_floor() else stats.accel_air
	var decel = stats.decel_ground if player.is_on_floor() else stats.decel_air
	
	var horizontal = player.velocity
	horizontal.y = 0.0
	
	if dir != Vector3.ZERO and not is_attacking:
		horizontal = horizontal.move_toward(dir * stats.max_speed, accel * delta)
	else:
		horizontal = horizontal.move_toward(Vector3.ZERO, decel * delta)
		
	return horizontal

func handle_rotation(dir: Vector3, is_locked_on: bool, is_attacking: bool, camera_rotation_y: float, delta: float) -> void:
	# Strafe Lock: Locked-on or Attacking
	if is_locked_on or is_attacking:
		var target_angle = camera_rotation_y
		if dir != Vector3.ZERO:
			target_angle = atan2(dir.x, dir.z) + PI
		player.rotation.y = lerp_angle(player.rotation.y, target_angle, stats.strafe_turn_speed * delta)
	# Adventure Mode: free turning face movement direction
	else:
		if dir != Vector3.ZERO:
			var target_angle = atan2(dir.x, dir.z) + PI
			player.rotation.y = lerp_angle(player.rotation.y, target_angle, stats.turn_speed * delta)
