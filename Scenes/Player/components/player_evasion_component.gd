extends Node
class_name PlayerEvasionComponent

signal evasion_started(type: int)

enum EvasionType { NONE, ROLL, DASH }
var current_evasion: EvasionType = EvasionType.NONE
var can_evade: bool = true
var evasion_vector: Vector3 = Vector3.ZERO

# Timers
var evasion_timer: float = 0.0
var evasion_cooldown_timer: float = 0.0

var player: CharacterBody3D
var stats: PlayerStats

func initialize(p_player: CharacterBody3D, p_stats: PlayerStats) -> void:
	player = p_player
	stats = p_stats

func update_timers(delta: float) -> void:
	if evasion_timer > 0.0:
		evasion_timer -= delta
		if evasion_timer <= 0.0:
			current_evasion = EvasionType.NONE
			
	if evasion_cooldown_timer > 0.0:
		evasion_cooldown_timer -= delta
		if evasion_cooldown_timer <= 0.0:
			can_evade = true

func process_input(dir: Vector3) -> void:
	if player.is_on_floor() and current_evasion == EvasionType.NONE and can_evade and not player.is_exhausted:
		if Input.is_action_just_pressed("roll"):
			if player.use_stamina(stats.roll_stamina_cost):
				start_evasion(EvasionType.ROLL, dir)
		elif Input.is_action_just_pressed("dash"):
			if player.use_stamina(stats.dash_stamina_cost):
				start_evasion(EvasionType.DASH, dir)

func start_evasion(type: EvasionType, input_dir: Vector3) -> void:
	current_evasion = type
	can_evade = false
	
	if input_dir != Vector3.ZERO:
		evasion_vector = input_dir.normalized()
	else:
		if type == EvasionType.ROLL:
			evasion_vector = player.transform.basis.z 
		else:
			evasion_vector = -player.transform.basis.z 

	var duration = stats.roll_duration if type == EvasionType.ROLL else stats.dash_duration
	evasion_timer = duration
	evasion_cooldown_timer = duration + stats.evasion_cooldown
	
	evasion_started.emit(type)

func apply_evasion_physics() -> void:
	var speed_to_use = stats.roll_speed if current_evasion == EvasionType.ROLL else stats.dash_speed
	player.velocity.x = evasion_vector.x * speed_to_use
	player.velocity.z = evasion_vector.z * speed_to_use
	
	if evasion_vector != Vector3.ZERO:
		player.rotation.y = atan2(evasion_vector.x, evasion_vector.z) + PI
