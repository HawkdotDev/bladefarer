extends Resource
class_name EnemyStats

# --- STATS ---
@export_group("Movement Stats")
@export var max_speed: float = 5.0
@export var acceleration: float = 8.0 
@export var rotation_speed: float = 8.0
@export var gravity: float = 9.8

# --- AI LOGIC ---
@export_group("AI Logic")
@export var detect_range: float = 15.0
@export var lose_aggro_range: float = 25.0
@export var attack_range: float = 2.5
@export var patrol_wait_time: float = 2.0

# --- AAA SENSORY SETTINGS ---
@export_group("AAA Sensory Settings")
@export var vision_angle: float = 110.0      # Vision Field of View (FOV) cone in degrees
@export var hearing_range: float = 10.0      # Distance at which player noises are detected
@export var melee_danger_dist: float = 3.5   # Optimal distance trigger to backpedal/evade melee
@export var suspicion_build_rate: float = 1.5 # Suspicion buildup speed multiplier
@export var suspicion_decay_rate: float = 0.8 # Suspicion decay speed multiplier
@export var lost_sight_timeout: float = 5.0  # Time in seconds before giving up chase when LOS breaks
@export var alert_allies_radius: float = 15.0 # Radius to notify nearby allies when player is spotted

# --- AAA COMBAT MANEUVER SETTINGS ---
@export_group("AAA Combat Maneuvers")
@export var strafe_speed: float = 3.5        # Circling speed
@export var backpedal_speed: float = 4.0     # Retracting speed

# --- MELEE COMBAT ---
@export_group("Melee Combat")
@export var damage: float = 10.0
@export var attack_duration: float = 0.3
@export var attack_cooldown: float = 1.5
@export var melee_lunge_speed: float = 12.0
@export var melee_retreat_speed: float = 15.0
@export var melee_windup_time: float = 0.4
@export var melee_recovery_time: float = 0.3
@export var melee_jump_velocity: float = 5.0
