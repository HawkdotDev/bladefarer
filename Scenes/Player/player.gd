extends CharacterBody3D

# MOVEMENT SETTINGS
@export_group("Movement")
@export var max_speed: float = 8.0
@export var accel_ground: float = 48.0
@export var decel_ground: float = 32.0
@export var accel_air: float = 12.0
@export var decel_air: float = 6.0
@export var turn_speed: float = 18.0

# JUMP SETTINGS
@export_group("Jump Physics")
@export var jump_height: float = 2.2
@export var jump_time_to_peak: float = 0.4
@export var fall_gravity_multiplier: float = 1.5
@export var max_jumps: int = 2 

# CAMERA SETTINGS
@export_group("Camera Look")
@export var mouse_sensitivity: float = 0.003
@export var min_pitch: float = -80.0
@export var max_pitch: float = 60.0

@export_group("Camera Zoom")
@export var min_zoom: float = 1.5
@export var max_zoom: float = 6.0
@export var zoom_step: float = 0.5

# NEW AUTO-ZOOM SETTINGS
@export_group("Camera Auto-Zoom")
@export var enable_auto_zoom: bool = true   # Turn this ON/OFF in Inspector
@export var combat_zoom_dist: float = 2.5   # Distance when Strafe Mode is ON
@export var adventure_zoom_dist: float = 4.0 # Distance when Strafe Mode is OFF

# COMBAT SETTINGS
@export_group("Combat")
@export var projectile_scene: PackedScene
@export var fire_rate: float = 0.5
@export var strafe_turn_speed: float = 30.0 

@onready var camera_mount: SpringArm3D = $CameraMount
@onready var muzzle: Marker3D = $Visuals/Muzzle 

# Physics variables
var jump_velocity: float
var jump_gravity: float
var fall_gravity: float
var jump_count: int = 0
var can_shoot: bool = true 
var is_combat_mode: bool = false 

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	camera_mount.top_level = true
	
	# Set the initial zoom based on our settings
	if enable_auto_zoom:
		camera_mount.spring_length = adventure_zoom_dist
	else:
		camera_mount.spring_length = 3.0 # Default fallback
	
	jump_gravity = (2.0 * jump_height) / (jump_time_to_peak * jump_time_to_peak)
	jump_velocity = jump_gravity * jump_time_to_peak
	fall_gravity = jump_gravity * fall_gravity_multiplier

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		camera_mount.rotation.y -= event.relative.x * mouse_sensitivity
		camera_mount.rotation.x -= event.relative.y * mouse_sensitivity
		camera_mount.rotation.x = clamp(camera_mount.rotation.x, deg_to_rad(min_pitch), deg_to_rad(max_pitch))

	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			camera_mount.spring_length -= zoom_step
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			camera_mount.spring_length += zoom_step
		camera_mount.spring_length = clamp(camera_mount.spring_length, min_zoom, max_zoom)

	if event.is_action_pressed("shoot") and can_shoot:
		shoot()

	# MODE TOGGLE LOGIC
	if event.is_action_pressed("toggle_mode"):
		is_combat_mode = !is_combat_mode

		# Only apply zoom if the feature is enabled in the Inspector
		if enable_auto_zoom:
			if is_combat_mode:
				camera_mount.spring_length = combat_zoom_dist
			else:
				camera_mount.spring_length = adventure_zoom_dist

func _physics_process(delta: float) -> void:
	camera_mount.position = position + Vector3(0, 1.5, 0)

	if is_on_floor():
		jump_count = 0 
	else:
		var gravity_to_apply = jump_gravity if velocity.y > 0 else fall_gravity
		velocity.y -= gravity_to_apply * delta

	if Input.is_action_just_pressed("ui_accept"):
		if is_on_floor() or jump_count < max_jumps:
			velocity.y = jump_velocity
			jump_count += 1

	var raw := Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	var dir := Vector3.ZERO
	
	if raw.length_squared() > 0:
		var cam_basis = camera_mount.global_transform.basis
		var cam_forward = -cam_basis.z
		cam_forward.y = 0.0
		cam_forward = cam_forward.normalized()
		
		var cam_right = cam_basis.x
		cam_right.y = 0.0
		cam_right = cam_right.normalized()
		
		dir = (cam_forward * -raw.y) + (cam_right * raw.x)

	# HYBRID ROTATION LOGIC
	if is_combat_mode:
		# MODE A: STRAFE
		var target_angle = camera_mount.rotation.y 
		rotation.y = lerp_angle(rotation.y, target_angle, strafe_turn_speed * delta)
		
	else:
		# MODE B: ADVENTURE
		if dir != Vector3.ZERO:
			# Keep PI here if the model faces backward during normal walking
			var target_angle = atan2(dir.x, dir.z) + PI
			rotation.y = lerp_angle(rotation.y, target_angle, turn_speed * delta)

	var accel: float = accel_ground if is_on_floor() else accel_air
	var decel: float = decel_ground if is_on_floor() else decel_air

	var horizontal: Vector3 = velocity
	horizontal.y = 0.0

	if dir != Vector3.ZERO:
		horizontal = horizontal.move_toward(dir * max_speed, accel * delta)
	else:
		horizontal = horizontal.move_toward(Vector3.ZERO, decel * delta)

	velocity.x = horizontal.x
	velocity.z = horizontal.z

	move_and_slide()
	
	if Input.is_action_just_pressed("ui_cancel"):
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		else:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func shoot() -> void:
	if not projectile_scene: return
	
	var new_projectile = projectile_scene.instantiate()
	get_tree().current_scene.add_child(new_projectile)
	new_projectile.global_position = muzzle.global_position
	new_projectile.global_rotation = muzzle.global_rotation
	
	can_shoot = false
	await get_tree().create_timer(fire_rate).timeout
	can_shoot = true
