extends Node
class_name PlayerCombatComponent

signal attack_started(combo_step: int)

var is_attacking: bool = false
var combo_count: int = 0
var can_attack: bool = true

# Timers
var attack_timer: float = 0.0
var combo_reset_timer: float = 0.0

var player: CharacterBody3D
var stats: PlayerStats

func initialize(p_player: CharacterBody3D, p_stats: PlayerStats) -> void:
	player = p_player
	stats = p_stats

func update_timers(delta: float) -> void:
	if attack_timer > 0.0:
		attack_timer -= delta
		if attack_timer <= 0.0:
			is_attacking = false
			can_attack = true
			
	if combo_reset_timer > 0.0:
		combo_reset_timer -= delta
		if combo_reset_timer <= 0.0:
			if not is_attacking:
				combo_count = 0
				print("Combo reset")

func perform_melee_attack(input_dir: Vector3) -> void:
	if player.is_exhausted or not player.use_stamina(stats.melee_stamina_cost):
		return
		
	is_attacking = true
	can_attack = false
	attack_timer = stats.melee_cooldown
	combo_reset_timer = stats.melee_cooldown + 0.8
	
	combo_count += 1
	if combo_count > 3:
		combo_count = 1
		
	attack_started.emit(combo_count)
	print("Melee Attack! Combo Step: ", combo_count)
	
	# Determine lunge vector
	var lunge_dir = -player.global_transform.basis.z.normalized()
	if input_dir != Vector3.ZERO:
		lunge_dir = input_dir.normalized()
		player.rotation.y = atan2(lunge_dir.x, lunge_dir.z) + PI
		
	# Apply initial lunge velocity
	player.velocity.x = lunge_dir.x * stats.attack_lunge_speed
	player.velocity.z = lunge_dir.z * stats.attack_lunge_speed

func cancel_attack() -> void:
	is_attacking = false
	can_attack = true
	attack_timer = 0.0
	combo_count = 0
	combo_reset_timer = 0.0
