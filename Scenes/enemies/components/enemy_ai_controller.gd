extends Node
class_name EnemyAIController

signal state_changed(new_state: int)

enum State { IDLE, PATROL, INVESTIGATE, CHASE, WINDUP, ATTACK, RECOVERY }
var current_state: State = State.IDLE

enum Maneuver { APPROACH, STRAFE_LEFT, STRAFE_RIGHT, STAND_GROUND, RETREAT }
var current_maneuver: Maneuver = Maneuver.APPROACH

enum AttackType { NORMAL, LEAP, THRUST }
var current_attack_type: AttackType = AttackType.NORMAL

var enemy: CharacterBody3D
var stats: EnemyStats
var move_comp: EnemyMovementComponent
var sensor_comp: EnemySensoryComponent
var combat_comp: EnemyCombatComponent
var player: Node3D

var noise_target_pos: Vector3 = Vector3.ZERO
var last_known_pos: Vector3 = Vector3.ZERO
var attack_direction: Vector3 = Vector3.ZERO # Cached during windup
var is_combat_search: bool = false

# Timers
var attack_cooldown_timer: float = 0.0
var state_timer: float = 0.0 # Multi-purpose timer for windup/recovery
var idle_timer: float = 0.0
var maneuver_timer: float = 0.0
var lost_sight_timer: float = 0.0
var path_update_timer: float = 0.0

func initialize(
	p_enemy: CharacterBody3D, 
	p_stats: EnemyStats, 
	p_move: EnemyMovementComponent, 
	p_sensor: EnemySensoryComponent, 
	p_combat: EnemyCombatComponent, 
	p_player: Node3D
) -> void:
	enemy = p_enemy
	stats = p_stats
	move_comp = p_move
	sensor_comp = p_sensor
	combat_comp = p_combat
	player = p_player
	
	idle_timer = 0.2 # wait for nav map sync
	
	# Connect sensory signals
	sensor_comp.noise_detected.connect(_on_noise_detected)
	sensor_comp.player_spotted.connect(_on_player_spotted)
	
	# Connect EventBus alert listener for squad communication
	EventBus.ally_alerted.connect(_on_ally_alerted)

func _exit_tree() -> void:
	# Prevent orphaned signal crashes when enemy is freed mid-game
	if EventBus.ally_alerted.is_connected(_on_ally_alerted):
		EventBus.ally_alerted.disconnect(_on_ally_alerted)

func update_ai(delta: float) -> Vector3:
	# 1. Update general timers
	if attack_cooldown_timer > 0.0: attack_cooldown_timer -= delta
	if state_timer > 0.0: state_timer -= delta
	if idle_timer > 0.0: idle_timer -= delta
	if path_update_timer > 0.0: path_update_timer -= delta
	
	if maneuver_timer > 0.0:
		maneuver_timer -= delta
	else:
		select_new_combat_maneuver()
		
	# 2. Combat sight loss timer
	var is_player_visible = sensor_comp.is_player_in_vision_cone()
	if current_state == State.CHASE or current_state == State.ATTACK:
		if is_player_visible:
			lost_sight_timer = stats.lost_sight_timeout
			last_known_pos = player.global_position
		else:
			lost_sight_timer -= delta
			if lost_sight_timer <= 0.0:
				# Break aggro and search last known position
				current_state = State.INVESTIGATE
				noise_target_pos = last_known_pos
				is_combat_search = true
				idle_timer = 0.0
				print("AI lost sight of player, entering search mode.")
				state_changed.emit(current_state)

	# 3. State execution
	var target_vel := Vector3.ZERO
	match current_state:
		State.IDLE:
			process_idle_state(delta)
		State.PATROL:
			target_vel = process_patrol_state(delta)
		State.INVESTIGATE:
			target_vel = process_investigate_state(delta)
		State.CHASE:
			target_vel = process_chase_state(delta)
		State.WINDUP:
			process_windup_state(delta)
		State.ATTACK:
			target_vel = process_attack_state(delta)
		State.RECOVERY:
			process_recovery_state(delta)
			
	return target_vel

func process_idle_state(_delta: float) -> void:
	if idle_timer <= 0.0:
		pick_new_patrol_point()
		current_state = State.PATROL
		state_changed.emit(current_state)
		
	# Sensory checks
	if current_state != State.INVESTIGATE:
		if sensor_comp.suspicion >= 1.0:
			enter_combat_mode()

func process_patrol_state(delta: float) -> Vector3:
	if move_comp.is_navigation_finished():
		idle_timer = stats.patrol_wait_time
		current_state = State.IDLE
		state_changed.emit(current_state)
		return Vector3.ZERO
		
	var next_pos = move_comp.get_next_path_position()
	move_comp.look_at_smooth(next_pos, delta)
	
	var dir = (next_pos - enemy.global_position).normalized()
	dir.y = 0.0
	
	# Sensory checks
	if current_state != State.INVESTIGATE:
		if sensor_comp.suspicion >= 1.0:
			enter_combat_mode()
			
	return dir * stats.max_speed

func process_investigate_state(delta: float) -> Vector3:
	move_comp.look_at_smooth(noise_target_pos, delta)
	move_comp.set_target_position(noise_target_pos)
	
	var next_pos = move_comp.get_next_path_position()
	var dist_to_noise = enemy.global_position.distance_to(noise_target_pos)
	
	# If player spotted during investigation
	if sensor_comp.suspicion >= 1.0:
		return Vector3.ZERO
		
	if dist_to_noise < 1.5 or move_comp.is_navigation_finished():
		current_state = State.IDLE
		idle_timer = 2.0 if is_combat_search else 1.5
		is_combat_search = false
		state_changed.emit(current_state)
		print("Enemy finished search, returning to idle.")
		return Vector3.ZERO
		
	var dir = (next_pos - enemy.global_position).normalized()
	dir.y = 0.0
	
	var speed_mult = 1.0 if is_combat_search else 0.6
	return dir * (stats.max_speed * speed_mult)

func process_chase_state(delta: float) -> Vector3:
	if not player:
		current_state = State.PATROL
		state_changed.emit(current_state)
		return Vector3.ZERO
		
	if enemy.dist_to_player > stats.lose_aggro_range:
		current_state = State.PATROL
		pick_new_patrol_point()
		state_changed.emit(current_state)
		return Vector3.ZERO
		
	var is_player_visible = sensor_comp.is_player_in_vision_cone()
	var target_destination = last_known_pos
	if is_player_visible:
		target_destination = player.global_position
		
	# 1. Melee Attack Transition -> WINDUP
	if is_player_visible and enemy.global_position.distance_to(player.global_position) <= stats.attack_range and attack_cooldown_timer <= 0.0:
		current_state = State.WINDUP
		
		# Decide attack type (10% Thrust, 15% Leap, 75% Normal)
		var r = randf()
		if r < 0.10:
			current_attack_type = AttackType.THRUST
			state_timer = stats.melee_windup_time * 0.5 # Extremely fast telegraph
		elif r < 0.25:
			current_attack_type = AttackType.LEAP
			state_timer = stats.melee_windup_time * 1.5 # Longer telegraph for heavy jump
		else:
			current_attack_type = AttackType.NORMAL
			state_timer = stats.melee_windup_time
			
		state_changed.emit(current_state)
		return Vector3.ZERO

	# 2. Pathfinding navigation (staggered to avoid CPU frame-time spikes)
	if path_update_timer <= 0.0:
		path_update_timer = randf_range(0.15, 0.25)
		move_comp.set_target_position(target_destination)
	
	if not is_player_visible and move_comp.is_navigation_finished():
		current_state = State.INVESTIGATE
		noise_target_pos = last_known_pos
		is_combat_search = true
		idle_timer = 0.0
		state_changed.emit(current_state)
		return Vector3.ZERO

	var next_pos = move_comp.get_next_path_position()
	
	if is_player_visible:
		move_comp.look_at_smooth(player.global_position, delta)
	else:
		move_comp.look_at_smooth(next_pos, delta)
		
	var dir_to_target = (target_destination - enemy.global_position).normalized()
	dir_to_target.y = 0.0
	
	var dir_path = (next_pos - enemy.global_position).normalized()
	if dir_path.length_squared() < 0.01:
		dir_path = dir_to_target
	dir_path.y = 0.0
	
	# Wall-Bounce Logic: If stuck on geometry, invert maneuver or abort retreat
	if enemy.is_on_wall():
		match current_maneuver:
			Maneuver.STRAFE_LEFT:
				current_maneuver = Maneuver.STRAFE_RIGHT
			Maneuver.STRAFE_RIGHT:
				current_maneuver = Maneuver.STRAFE_LEFT
			Maneuver.RETREAT:
				current_maneuver = Maneuver.STRAFE_LEFT if randf() > 0.5 else Maneuver.STRAFE_RIGHT
	
	# Maneuvers during visual chase
	if is_player_visible:
		match current_maneuver:
			Maneuver.APPROACH:
				return dir_path * stats.max_speed
			Maneuver.STRAFE_LEFT:
				var tangent = Vector3(dir_to_target.z, 0.0, -dir_to_target.x).normalized()
				var target_dir = (tangent * 0.8 + dir_path * 0.2).normalized()
				return target_dir * stats.strafe_speed
			Maneuver.STRAFE_RIGHT:
				var tangent = Vector3(-dir_to_target.z, 0.0, dir_to_target.x).normalized()
				var target_dir = (tangent * 0.8 + dir_path * 0.2).normalized()
				return target_dir * stats.strafe_speed
			Maneuver.RETREAT:
				if enemy.global_position.distance_to(player.global_position) > stats.attack_range * 1.5:
					# Clamp retreat distance to prevent backing up endlessly
					current_maneuver = Maneuver.STRAFE_LEFT if randf() > 0.5 else Maneuver.STRAFE_RIGHT
					return Vector3.ZERO
				var target_dir = -dir_to_target
				return target_dir * stats.melee_retreat_speed
			Maneuver.STAND_GROUND:
				return Vector3.ZERO
				
	return dir_path * stats.max_speed

func process_windup_state(delta: float) -> void:
	if not player:
		current_state = State.PATROL
		state_changed.emit(current_state)
		return
		
	# Lock eyes on player, but don't move
	move_comp.look_at_smooth(player.global_position, delta * 2.0)
	
	if state_timer <= 0.0:
		# Commit to attack direction
		attack_direction = (player.global_position - enemy.global_position).normalized()
		attack_direction.y = 0.0
		
		# Jump impulse! (Only for LEAP attacks)
		if current_attack_type == AttackType.LEAP and enemy.is_on_floor():
			enemy.velocity.y = stats.melee_jump_velocity
			
		combat_comp.start_melee_attack()
		current_state = State.ATTACK
		state_changed.emit(current_state)

func process_attack_state(_delta: float) -> Vector3:
	if not player:
		combat_comp.stop_melee_attack()
		current_state = State.PATROL
		state_changed.emit(current_state)
		return Vector3.ZERO
		
	# Do NOT look_at_smooth during the lunge. We are committed to the jump arc.
	
	# If attack duration finishes, switch to recovery stiffness
	if not combat_comp.is_attacking:
		current_state = State.RECOVERY
		state_timer = stats.melee_recovery_time
		state_changed.emit(current_state)
		return Vector3.ZERO
		
	# High-speed forward lunge (locked direction)
	var speed = stats.melee_lunge_speed
	if current_attack_type == AttackType.NORMAL:
		speed *= 0.6 # Normal attacks are slower/shorter
	elif current_attack_type == AttackType.THRUST:
		speed *= 1.5 # Thrust attacks are blindingly fast
	return attack_direction * speed

func process_recovery_state(_delta: float) -> void:
	# Stand still for a moment, vulnerable
	if state_timer <= 0.0:
		attack_cooldown_timer = stats.attack_cooldown
		current_state = State.CHASE
		
		# Force a retreat or strafe to regain spacing (Highly aggressive tuning)
		var r = randf()
		if r < 0.15: # 15% chance to retreat
			current_maneuver = Maneuver.RETREAT
		elif r < 0.40: # 25% chance to strafe left
			current_maneuver = Maneuver.STRAFE_LEFT
		elif r < 0.65: # 25% chance to strafe right
			current_maneuver = Maneuver.STRAFE_RIGHT
		else: # 35% chance to immediately re-engage
			current_maneuver = Maneuver.APPROACH
		maneuver_timer = randf_range(1.0, 1.5)
		
		state_changed.emit(current_state)

func pick_new_patrol_point() -> void:
	var random_dir = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)).normalized()
	var random_dist = randf_range(3.0, 10.0)
	var target = enemy.home_position + Vector3(random_dir.x, 0.0, random_dir.y) * random_dist
	move_comp.set_target_position(target)

func select_new_combat_maneuver() -> void:
	maneuver_timer = randf_range(1.5, 2.5)
	var r = randf()
	if r < 0.60: # 60% chance to Approach (Aggressive)
		current_maneuver = Maneuver.APPROACH
	elif r < 0.725: # 12.5% chance to Strafe Left
		current_maneuver = Maneuver.STRAFE_LEFT
	elif r < 0.85: # 12.5% chance to Strafe Right
		current_maneuver = Maneuver.STRAFE_RIGHT
	else: # 15% chance to Retreat
		current_maneuver = Maneuver.RETREAT

func enter_combat_mode() -> void:
	current_state = State.CHASE
	sensor_comp.suspicion = 1.0
	last_known_pos = player.global_position
	lost_sight_timer = stats.lost_sight_timeout
	alert_nearby_allies()
	state_changed.emit(current_state)
	print("Enemy spotted player! Entering combat!")

func alert_nearby_allies() -> void:
	if not player: return
	# Decoupled EventBus alert broadcast
	EventBus.ally_alerted.emit(enemy, player.global_position, stats.alert_allies_radius)

func receive_alert(target_pos: Vector3) -> void:
	if current_state == State.IDLE or current_state == State.PATROL or current_state == State.INVESTIGATE:
		noise_target_pos = target_pos
		current_state = State.INVESTIGATE
		is_combat_search = true
		idle_timer = 0.0
		sensor_comp.suspicion = 0.5
		state_changed.emit(current_state)
		print("Enemy alerted by ally to inspect threat at: ", target_pos)

func _on_ally_alerted(sender: Node3D, target_pos: Vector3, alert_radius: float) -> void:
	if sender != enemy:
		var dist = enemy.global_position.distance_to(sender.global_position)
		if dist < alert_radius:
			receive_alert(target_pos)

func _on_noise_detected(pos: Vector3) -> void:
	noise_target_pos = pos
	current_state = State.INVESTIGATE
	is_combat_search = false
	idle_timer = 0.0
	state_changed.emit(current_state)
	print("Enemy Alert: Noise detected at position: ", pos)

func _on_player_spotted() -> void:
	enter_combat_mode()
