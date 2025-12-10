extends Area3D

@export var speed: float = 20.0
@export var damage: float = 10.0
# Controls how fast the bullet drops. 
# 9.8 is earth gravity, try values like 2.0 or 5.0 for a "floatier" feel.
@export var drop_gravity: float = 5.0 

var _vertical_velocity: float = 0.0

func _physics_process(delta):
	# 1. Move Forward (Local direction)
	# This keeps the bullet moving in the direction it was shot
	position -= transform.basis.z * speed * delta
	
	# 2. Calculate Gravity (Global direction)
	# Increase the downward velocity over time
	_vertical_velocity += drop_gravity * delta
	
	# 3. Apply Drop
	# We use global_position.y to ensure it always drops toward the actual ground,
	# regardless of the bullet's rotation or parent.
	global_position.y -= _vertical_velocity * delta

# --- IMPORTANT: THIS FUNCTION MUST BE CONNECTED VIA SIGNALS ---
func _on_body_entered(body: Node3D):
	# 1. Ignore the Player
	if body.is_in_group("Player"):
		return

	# 2. Deal Damage
	if body.has_method("take_damage"):
		body.take_damage(damage)
	
	# 3. Destroy the bullet
	queue_free()

func _on_visible_on_screen_notifier_3d_screen_exited():
	queue_free()
