extends CharacterBody3D

@export var stats: EnemyStats

var nav_agent: NavigationAgent3D
var raycast: RayCast3D
var hitbox: Area3D

var sensory_component: EnemySensoryComponent
var movement_component: EnemyMovementComponent
var combat_component: EnemyCombatComponent
var ai_controller: EnemyAIController

var player: Node3D = null
var home_position: Vector3
var dist_to_player: float = INF

# Backwards compatibility receiver for squad alert broadcasts
func receive_alert(target_pos: Vector3) -> void:
	if ai_controller:
		ai_controller.receive_alert(target_pos)

func _ready() -> void:
	add_to_group("Enemies")
	
	home_position = global_position
	
	# Fallback if no stats resource is provided via inspector
	if not stats:
		stats = EnemyStats.new()
	
	# Self-healing: find or create required child nodes
	nav_agent = _get_or_create_child("NavigationAgent3D", NavigationAgent3D) as NavigationAgent3D
	raycast = _get_or_create_child("RayCast3D", RayCast3D) as RayCast3D
	raycast.add_exception(self) # Prevent raycast from hitting the enemy itself
	hitbox = _find_or_create_hitbox()
	
	# Find player node (deferred if not yet spawned)
	_find_player()
		
	# Instantiate and attach components dynamically
	sensory_component = EnemySensoryComponent.new()
	movement_component = EnemyMovementComponent.new()
	combat_component = EnemyCombatComponent.new()
	ai_controller = EnemyAIController.new()
	
	add_child(sensory_component)
	add_child(movement_component)
	add_child(combat_component)
	add_child(ai_controller)
	
	# Initialize components
	sensory_component.initialize(self, stats, raycast, player)
	movement_component.initialize(self, stats, nav_agent)
	combat_component.initialize(self, stats, hitbox)
	ai_controller.initialize(self, stats, movement_component, sensory_component, combat_component, player)

func _physics_process(delta: float) -> void:
	# Continuous player lookup if missing (bulletproof late-spawning fallback)
	if not player:
		_find_player()
		if player:
			sensory_component.player = player
			ai_controller.player = player
			
	# Cache player distance once per frame
	if player:
		dist_to_player = global_position.distance_to(player.global_position)
	else:
		dist_to_player = INF

	# Update sensory limits and suspicion levels
	sensory_component.update_sensory(delta, ai_controller.current_state)

	# Update melee attack duration timers
	combat_component.update_timers(delta)

	# Apply gravity FIRST so it doesn't instantly zero out AI jump impulses
	movement_component.apply_gravity(delta)

	# Execute AI decisions and fetch target horizontal velocity
	var target_vel = ai_controller.update_ai(delta)

	# Apply horizontal velocity integration
	movement_component.apply_velocity(target_vel, delta)

	# Unified movement execution
	move_and_slide()

# --- Self-Healing Helpers ---

func _get_or_create_child(node_name: String, node_type: Variant) -> Node:
	var node = get_node_or_null(node_name)
	if node:
		return node
	var new_node = node_type.new()
	new_node.name = node_name
	add_child(new_node)
	push_warning("Enemy: '%s' not found in scene tree — auto-created." % node_name)
	return new_node

func _find_or_create_hitbox() -> Area3D:
	var h = get_node_or_null("Components/Hitbox") as Area3D
	if h: return h
	
	# Fallback: create a hitbox at front
	var comps = get_node_or_null("Components")
	if not comps:
		comps = Node.new()
		comps.name = "Components"
		add_child(comps)
		
	h = Area3D.new()
	h.name = "Hitbox"
	
	var shape = CollisionShape3D.new()
	var cap = CapsuleShape3D.new()
	cap.radius = 0.5
	cap.height = 1.0
	shape.shape = cap
	shape.position = Vector3(0, 0, -1.0) # slightly in front
	
	h.add_child(shape)
	comps.add_child(h)
	push_warning("Enemy: 'Components/Hitbox' not found — auto-created.")
	return h

func _find_player() -> void:
	var players = get_tree().get_nodes_in_group("Player")
	if players.size() > 0:
		player = players[0]
