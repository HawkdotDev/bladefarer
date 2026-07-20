extends Node
class_name EnemyCombatComponent

var enemy: CharacterBody3D
var stats: EnemyStats
var hitbox: Area3D
var active_attack_timer: float = 0.0
var is_attacking: bool = false

func initialize(p_enemy: CharacterBody3D, p_stats: EnemyStats, p_hitbox: Area3D) -> void:
	enemy = p_enemy
	stats = p_stats
	hitbox = p_hitbox
	
	if hitbox:
		# Connect signal safely
		if not hitbox.body_entered.is_connected(_on_hitbox_body_entered):
			hitbox.body_entered.connect(_on_hitbox_body_entered)
		# Ensure it starts disabled
		hitbox.monitoring = false
		hitbox.monitorable = false

func update_timers(delta: float) -> void:
	if is_attacking:
		active_attack_timer -= delta
		if active_attack_timer <= 0.0:
			stop_melee_attack()

func start_melee_attack() -> void:
	if not hitbox or is_attacking: return
	
	is_attacking = true
	active_attack_timer = stats.attack_duration
	hitbox.monitoring = true
	hitbox.monitorable = true

func stop_melee_attack() -> void:
	if not is_attacking: return
	
	is_attacking = false
	if hitbox:
		# Defer disabling physics properties to avoid Godot errors during physics step
		hitbox.set_deferred("monitoring", false)
		hitbox.set_deferred("monitorable", false)

func _on_hitbox_body_entered(body: Node3D) -> void:
	if not is_attacking: return
	
	if body.is_in_group("Player"):
		if body.has_method("take_damage"):
			body.take_damage(stats.damage)
		else:
			print("Enemy Hitbox struck Player! Deal damage: ", stats.damage)
