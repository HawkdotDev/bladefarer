extends Node
class_name EnemyMovementComponent

var enemy: CharacterBody3D
var stats: EnemyStats
var nav_agent: NavigationAgent3D

func initialize(p_enemy: CharacterBody3D, p_stats: EnemyStats, p_nav_agent: NavigationAgent3D) -> void:
	enemy = p_enemy
	stats = p_stats
	nav_agent = p_nav_agent

func apply_gravity(delta: float) -> void:
	if not enemy.is_on_floor():
		enemy.velocity.y -= stats.gravity * delta
	else:
		enemy.velocity.y = 0.0

func apply_velocity(target_vel: Vector3, delta: float) -> void:
	enemy.velocity.x = move_toward(enemy.velocity.x, target_vel.x, stats.acceleration * delta)
	enemy.velocity.z = move_toward(enemy.velocity.z, target_vel.z, stats.acceleration * delta)

func look_at_smooth(target: Vector3, delta: float) -> void:
	var dir = target - enemy.global_position
	dir.y = 0.0
	if dir.length_squared() > 0.01:
		var target_rot = atan2(dir.x, dir.z)
		enemy.rotation.y = lerp_angle(enemy.rotation.y, target_rot + PI, stats.rotation_speed * delta)

func set_target_position(pos: Vector3) -> void:
	nav_agent.target_position = pos

func get_next_path_position() -> Vector3:
	var next_pos = nav_agent.get_next_path_position()
	# Plug-and-play fallback: if no NavMesh exists, Godot returns the current position.
	# In that case, fallback to moving directly toward the target.
	if enemy.global_position.distance_to(next_pos) < 0.1:
		return nav_agent.target_position
	return next_pos

func is_navigation_finished() -> bool:
	if nav_agent.is_navigation_finished():
		return true
	# Fallback if no navmesh exists
	if enemy.global_position.distance_to(nav_agent.target_position) < 1.0:
		return true
	return false
