extends Node
class_name EnemySensoryComponent

signal noise_detected(position: Vector3)
signal player_spotted()

var enemy: CharacterBody3D
var stats: EnemyStats
var raycast: RayCast3D
var player: Node3D

var suspicion: float = 0.0
var cos_half_vision_angle: float = 0.0

func initialize(p_enemy: CharacterBody3D, p_stats: EnemyStats, p_raycast: RayCast3D, p_player: Node3D) -> void:
	enemy = p_enemy
	stats = p_stats
	raycast = p_raycast
	player = p_player
	
	# Precalculate FOV dot product threshold for optimized checking
	cos_half_vision_angle = cos(deg_to_rad(stats.vision_angle / 2.0))
	
	# Event-driven hearing connection
	EventBus.player_noise_created.connect(_on_player_noise_created)

func _exit_tree() -> void:
	# Prevent orphaned signal crashes when enemy is freed mid-game
	if EventBus.player_noise_created.is_connected(_on_player_noise_created):
		EventBus.player_noise_created.disconnect(_on_player_noise_created)

func update_sensory(delta: float, current_state: int) -> void:
	var is_player_visible = is_player_in_vision_cone()
	
	if is_player_visible:
		# Buildup suspicion faster when closer
		var proximity = clamp(1.0 - (enemy.global_position.distance_to(player.global_position) / stats.detect_range), 0.1, 1.0)
		suspicion += proximity * stats.suspicion_build_rate * delta
		suspicion = clamp(suspicion, 0.0, 1.0)
		
		if suspicion >= 1.0 and current_state != 3 and current_state != 4: # State.CHASE, State.ATTACK
			player_spotted.emit()
	else:
		# Decay suspicion slowly when out of sight
		suspicion -= stats.suspicion_decay_rate * delta
		suspicion = clamp(suspicion, 0.0, 1.0)

func is_player_in_vision_cone() -> bool:
	if not player: return false
	
	# 1. Distance check
	var dist = enemy.global_position.distance_to(player.global_position)
	if dist > stats.detect_range:
		return false
		
	# 2. Vector Dot Product FOV check (Optimized: avoids expensive acos math)
	var to_player = (player.global_position - enemy.global_position).normalized()
	var forward = -enemy.global_transform.basis.z.normalized()
	
	if forward.dot(to_player) < cos_half_vision_angle:
		return false
		
	# 3. Direct line of sight check
	return has_line_of_sight()

func has_line_of_sight() -> bool:
	if not player: return false
	var target_spot = player.global_position + Vector3(0, 1.0, 0)
	
	raycast.target_position = raycast.to_local(target_spot)
	raycast.force_raycast_update()
	
	if raycast.is_colliding():
		return raycast.get_collider().is_in_group("Player")
	return false

func _on_player_noise_created(pos: Vector3, _noise_type: String) -> void:
	if not enemy or not enemy.ai_controller: return
	var current_state = enemy.ai_controller.current_state
	if current_state == 0 or current_state == 1: # State.IDLE, State.PATROL
		var dist = enemy.global_position.distance_to(pos)
		if dist <= stats.hearing_range:
			noise_detected.emit(pos)
