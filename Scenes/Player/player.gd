extends CharacterBody3D

@export var stats: PlayerStats

var camera_mount: SpringArm3D

var movement_component: PlayerMovementComponent
var evasion_component: PlayerEvasionComponent
var combat_component: PlayerCombatComponent
var camera_component: PlayerCameraComponent
var targeting_component: PlayerTargetingComponent

# Core Vitals
var current_health: float = 100.0
var current_stamina: float = 100.0
var last_emitted_stamina: float = -1.0
var stamina_regen_timer: float = 0.0
var is_exhausted: bool = false

# Melee Lock-On State
var is_locked_on: bool = false

# AAA Noise Throttling States
var was_attacking_last_frame: bool = false
var was_evading_last_frame: int = 0
var step_distance_counter: float = 0.0
const STEP_NOISE_THRESHOLD: float = 2.0

# Backwards compatibility getters (protects enemy.gd detection loops)
var is_attacking: bool:
	get:
		return combat_component.is_attacking if combat_component else false

var current_evasion: int:
	get:
		return evasion_component.current_evasion if evasion_component else 0

func _enter_tree() -> void:
	add_to_group("Player")

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	
	# Self-healing: find or create CameraMount
	camera_mount = get_node_or_null("CameraMount") as SpringArm3D
	if not camera_mount:
		camera_mount = SpringArm3D.new()
		camera_mount.name = "CameraMount"
		camera_mount.spring_length = 3.15
		camera_mount.position = Vector3(0, 1.15, 0)
		add_child(camera_mount)
		var cam = Camera3D.new()
		cam.name = "Camera3D"
		camera_mount.add_child(cam)
		cam.make_current()
		push_warning("Player: CameraMount not found in scene tree — auto-created.")
	
	# Instantiate and attach components dynamically
	movement_component = PlayerMovementComponent.new()
	evasion_component = PlayerEvasionComponent.new()
	combat_component = PlayerCombatComponent.new()
	camera_component = PlayerCameraComponent.new()
	targeting_component = PlayerTargetingComponent.new()
	
	add_child(movement_component)
	add_child(evasion_component)
	add_child(combat_component)
	add_child(camera_component)
	add_child(targeting_component)
	
	# Auto-spawn HUD for true plug-and-play
	var hud_scene = load("res://Scenes/UI/hud.tscn")
	if hud_scene:
		var hud = hud_scene.instantiate()
		hud.name = "PlayerHUD"
		add_child(hud)
	
	# Fallback if no stats resource is provided via the inspector
	if not stats:
		stats = PlayerStats.new()
		
	movement_component.initialize(self, stats)
	evasion_component.initialize(self, stats)
	combat_component.initialize(self, stats)
	camera_component.initialize(self, stats, camera_mount)
	
	# The targeting component needs a reference to the active Camera3D for screen calculations
	var cam_node = camera_mount.get_node("Camera3D") as Camera3D
	targeting_component.initialize(self, cam_node, stats)
	
	# Initialize vitals
	current_health = stats.max_health
	current_stamina = stats.max_stamina
	
	# Connect signals
	evasion_component.evasion_started.connect(_on_evasion_started)
	
	# Emit initial values after a brief delay to ensure UI is ready
	call_deferred("_emit_initial_vitals")

func _emit_initial_vitals() -> void:
	EventBus.player_health_changed.emit(current_health, stats.max_health)
	EventBus.player_stamina_changed.emit(current_stamina, stats.max_stamina)

func _unhandled_input(event: InputEvent) -> void:
	# Camera motion
	if event is InputEventMouseMotion:
		camera_component.handle_mouse_look(event, is_locked_on)
		
	# Camera manual zoom scroll
	if event is InputEventMouseButton and (event.button_index == MOUSE_BUTTON_WHEEL_UP or event.button_index == MOUSE_BUTTON_WHEEL_DOWN):
		camera_component.handle_zoom_scroll(event)

	# Melee Lock-On Toggle (Caps Lock) - Enhanced AAA Lock-On
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_CAPSLOCK:
		is_locked_on = targeting_component.toggle_lock_on()
		camera_component.update_camera_zoom(is_locked_on)

	# Run Toggle (Alt) - Event-driven guarantees it triggers while holding WASD
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ALT or event.physical_keycode == KEY_ALT or event.is_action("run"):
			movement_component.toggle_run()

	# Melee Combat Swing Input
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if combat_component.can_attack and evasion_component.current_evasion == 0:
			var raw_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
			var input_vec = get_camera_relative_direction(raw_dir)
			combat_component.perform_melee_attack(input_vec)

func _physics_process(delta: float) -> void:
	# Keep camera following player position (and track target if locked on)
	camera_component.update_camera_position(targeting_component.current_target)
	
	# Process delta-time counters
	evasion_component.update_timers(delta)
	combat_component.update_timers(delta)
	
	# Update Targeting System
	targeting_component.process_targeting(delta)
	is_locked_on = (targeting_component.current_target != null)
	
	# If lock breaks dynamically (e.g. enemy dies), reset camera zoom
	if not is_locked_on and camera_mount.spring_length < stats.normal_dist:
		camera_component.update_camera_zoom(false)

	# Handle stamina regeneration
	if stamina_regen_timer > 0.0:
		stamina_regen_timer -= delta
	elif current_stamina < stats.max_stamina:
		current_stamina += stats.stamina_regen_rate * delta
		if current_stamina >= stats.max_stamina:
			current_stamina = stats.max_stamina
		
		# Recover from exhaustion when stamina passes threshold
		if is_exhausted and current_stamina >= stats.stamina_exhaustion_threshold:
			is_exhausted = false
			
		_emit_stamina_if_changed()

	# Gravity physics
	movement_component.apply_gravity(delta)

	# Get input direction relative to the camera basis
	var raw := Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	var dir := get_camera_relative_direction(raw)

	# Check roll/dash input commands
	evasion_component.process_input(dir)

	if evasion_component.current_evasion != 0:
		# Evasion movement physics overrides standard controls
		evasion_component.apply_evasion_physics()
	else:
		# Standard movement logic
		movement_component.handle_jump(combat_component.is_attacking)
		
		# Align yaw rotation (strafe lock vs free turn)
		movement_component.handle_rotation(
			dir, 
			is_locked_on, 
			combat_component.is_attacking, 
			camera_mount.rotation.y, 
			delta
		)
		
		# Decelerate / accelerate walk speed
		var horizontal = movement_component.calculate_horizontal_velocity(
			dir, 
			combat_component.is_attacking, 
			delta
		)
		velocity.x = horizontal.x
		velocity.z = horizontal.z

	# Execute final motion vectors
	move_and_slide()

	# Emit throttled noise events to EventBus for decoupled sensory checks
	if combat_component.is_attacking:
		if not was_attacking_last_frame:
			EventBus.player_noise_created.emit(global_position, "attack")
	elif evasion_component.current_evasion != 0:
		if was_evading_last_frame == 0:
			EventBus.player_noise_created.emit(global_position, "evasion")
	elif velocity.length() > 3.0 and is_on_floor():
		# Throttled footprint noise based on distance traveled
		var flat_velocity = Vector3(velocity.x, 0.0, velocity.z)
		step_distance_counter += flat_velocity.length() * delta
		if step_distance_counter >= STEP_NOISE_THRESHOLD:
			step_distance_counter = 0.0
			EventBus.player_noise_created.emit(global_position, "footstep")
			
	was_attacking_last_frame = combat_component.is_attacking
	was_evading_last_frame = evasion_component.current_evasion

	if Input.is_action_just_pressed("ui_cancel"):
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		else:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func get_camera_relative_direction(input_vec: Vector2) -> Vector3:
	if input_vec.length_squared() == 0.0:
		return Vector3.ZERO
	var cam_basis := camera_mount.global_transform.basis
	var forward := Vector3(-cam_basis.z.x, 0.0, -cam_basis.z.z).normalized()
	var right := Vector3(cam_basis.x.x, 0.0, cam_basis.x.z).normalized()
	return (forward * -input_vec.y + right * input_vec.x).normalized()

func _on_evasion_started(_type: int) -> void:
	# Rolling/Dashing instantly interrupts melee attacks
	if combat_component.is_attacking:
		combat_component.cancel_attack()

func take_damage(amount: float) -> void:
	# If evading, player might be invincible (optional to add here later)
	current_health -= amount
	current_health = clamp(current_health, 0.0, stats.max_health)
	
	EventBus.player_health_changed.emit(current_health, stats.max_health)
	
	if current_health <= 0.0:
		die()

func die() -> void:
	print("Player has died!")
	# Add death logic here later (ragdoll, restart screen, etc.)

func use_stamina(amount: float) -> bool:
	if is_exhausted:
		return false
		
	current_stamina -= amount
	stamina_regen_timer = stats.stamina_regen_delay
	
	if current_stamina <= 0.0:
		is_exhausted = true
		
	_emit_stamina_if_changed(true)
	return true

func _emit_stamina_if_changed(force: bool = false) -> void:
	if force or abs(current_stamina - last_emitted_stamina) >= 0.25 or current_stamina <= 0.0 or current_stamina >= stats.max_stamina:
		last_emitted_stamina = current_stamina
		EventBus.player_stamina_changed.emit(current_stamina, stats.max_stamina)
