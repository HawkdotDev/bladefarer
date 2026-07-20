extends Area3D
class_name Bullet

@export var speed: float = 20.0
@export var damage: float = 10.0
@export var drop_gravity: float = 5.0 
@export var lifetime: float = 3.0
@export var target_group: String = "Player"

var shooter: Node3D = null
var _vertical_velocity: float = 0.0

func _ready() -> void:
	# Auto-connect signals so bullet works out-of-the-box without editor wiring
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	var notifier = get_node_or_null("VisibleOnScreenNotifier3D") as VisibleOnScreenNotifier3D
	if notifier and not notifier.screen_exited.is_connected(_on_visible_on_screen_notifier_3d_screen_exited):
		notifier.screen_exited.connect(_on_visible_on_screen_notifier_3d_screen_exited)

func _physics_process(delta: float) -> void:
	# 1. Lifetime limit
	lifetime -= delta
	if lifetime <= 0.0:
		queue_free()
		return

	# 2. Move Forward (Global coordinates)
	global_position += -global_transform.basis.z * speed * delta
	
	# 3. Calculate Gravity Drop
	_vertical_velocity += drop_gravity * delta
	global_position.y -= _vertical_velocity * delta

func _on_body_entered(body: Node3D) -> void:
	# Ignore the shooter who fired this bullet
	if shooter and body == shooter:
		return

	# Deal damage to target group
	if body.is_in_group(target_group):
		if body.has_method("take_damage"):
			body.take_damage(damage)
		queue_free()
	# Destroy on hit with world barriers, floors, or environment
	elif body is StaticBody3D or body.is_in_group("Environment") or body is GridMap:
		queue_free()

func _on_visible_on_screen_notifier_3d_screen_exited() -> void:
	# Backup cleanup when offscreen
	queue_free()
