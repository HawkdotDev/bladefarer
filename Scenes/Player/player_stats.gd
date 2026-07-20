extends Resource
class_name PlayerStats

@export_group("Core Vitals")
@export var max_health: float = 100.0
@export var max_stamina: float = 100.0

@export_group("Stamina System (AAA)")
@export var stamina_regen_rate: float = 35.0
@export var stamina_regen_delay: float = 1.0   # Wait 1s after action before regen
@export var stamina_exhaustion_threshold: float = 15.0 # Need 15 stamina to recover from exhaustion
@export var run_stamina_drain: float = 6.0     # Drain per second while running (slow drain)
@export var jump_stamina_cost: float = 15.0
@export var roll_stamina_cost: float = 25.0
@export var dash_stamina_cost: float = 15.0
@export var melee_stamina_cost: float = 20.0

@export_group("Movement")
@export var walk_speed: float = 3.5
@export var run_speed: float = 8.0
@export var accel_ground: float = 48.0
@export var decel_ground: float = 32.0
@export var accel_air: float = 12.0
@export var decel_air: float = 6.0
@export var turn_speed: float = 18.0

@export_group("Jump Physics")
@export var jump_height: float = 2.2
@export var jump_time_to_peak: float = 0.4
@export var fall_gravity_multiplier: float = 1.5
@export var max_jumps: int = 2 

@export_group("Evasion Actions")
@export var roll_speed: float = 14.0       
@export var roll_duration: float = 0.6     
@export var dash_speed: float = 25.0       
@export var dash_duration: float = 0.3     
@export var evasion_cooldown: float = 0.05

@export_group("Camera Look")
@export var mouse_sensitivity: float = 0.003
@export var min_pitch: float = -80.0
@export var max_pitch: float = 60.0

@export_group("Camera Zoom Levels")
@export var min_zoom: float = 1.5
@export var max_zoom: float = 6.0
@export var zoom_step: float = 0.5
@export var enable_auto_zoom: bool = true   
@export var normal_dist: float = 4.0        # Adventure Mode
@export var shooting_stance_dist: float = 2.5 # Press '1' (Ready Bow)
@export var aiming_dist: float = 1.8        # Hold 'E' (Draw Bow)

# SHOOTING SETTINGS
@export_group("Shooting Mechanics")
@export var projectile_scene: PackedScene
@export var strafe_turn_speed: float = 30.0 
@export var aiming_move_speed: float = 2.5   # Speed while holding 'E'

# MELEE SETTINGS
@export_group("Melee Combat")
@export var melee_damage: float = 15.0
@export var melee_cooldown: float = 0.4
@export var attack_lunge_speed: float = 6.0
