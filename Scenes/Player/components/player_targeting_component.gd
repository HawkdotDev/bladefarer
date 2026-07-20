extends Node
class_name PlayerTargetingComponent

var player: CharacterBody3D
var camera: Camera3D
var stats: PlayerStats

var current_target: Node3D = null
var lock_range: float = 15.0
var break_range: float = 20.0

# A simple visual marker spawned on the target
var reticle: MeshInstance3D

func initialize(p_player: CharacterBody3D, p_camera: Camera3D, p_stats: PlayerStats) -> void:
	player = p_player
	camera = p_camera
	stats = p_stats
	
	# Create a simple red ring/sphere reticle
	reticle = MeshInstance3D.new()
	var mesh = SphereMesh.new()
	mesh.radius = 0.2
	mesh.height = 0.4
	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color(1, 0, 0, 0.8)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.no_depth_test = true # Always draw on top
	mesh.material = mat
	reticle.mesh = mesh
	reticle.visible = false
	reticle.top_level = true # Ensures it renders globally, ignoring Node parent transforms
	player.add_child(reticle)

func toggle_lock_on() -> bool:
	if current_target != null:
		clear_target()
		return false
	else:
		return find_best_target()

func find_best_target() -> bool:
	var enemies = get_tree().get_nodes_in_group("Enemies")
	var best_target: Node3D = null
	var best_score: float = INF
	
	var cam_forward = -camera.global_transform.basis.z.normalized()
	var cam_pos = camera.global_position
	
	for enemy in enemies:
		if not is_instance_valid(enemy): continue
		
		# Assume enemy has a 'stats' variable or 'current_health' to check if dead
		# (If not, we just check distance)
		
		var dist = player.global_position.distance_to(enemy.global_position)
		if dist > lock_range:
			continue
			
		var dir_to_enemy = (enemy.global_position - cam_pos).normalized()
		var dot = cam_forward.dot(dir_to_enemy)
		
		# Must be somewhat in front of the camera
		if dot < 0.0:
			continue
			
		# Score: Lower is better. Heavily penalize things far away or at the edge of the screen
		# dot is 1.0 if perfectly centered. (1.0 - dot) is 0 if centered, growing as it moves to the edge.
		var angle_penalty = (1.0 - dot) * 20.0 
		var score = dist + angle_penalty
		
		# Simple line of sight check
		if has_line_of_sight(enemy):
			if score < best_score:
				best_score = score
				best_target = enemy
				
	if best_target != null:
		current_target = best_target
		reticle.visible = true
		return true
		
	return false

func clear_target() -> void:
	current_target = null
	reticle.visible = false

func has_line_of_sight(target: Node3D) -> bool:
	var space_state = player.get_world_3d().direct_space_state
	# Cast from chest height to chest height
	var origin = player.global_position + Vector3(0, 1.0, 0)
	var end = target.global_position + Vector3(0, 1.0, 0)
	
	var query = PhysicsRayQueryParameters3D.create(origin, end)
	# Exclude player and target from the raycast collision (so it only hits walls)
	query.exclude = [player.get_rid(), target.get_rid()]
	
	var result = space_state.intersect_ray(query)
	return result.is_empty() # True if nothing blocked the ray

func process_targeting(_delta: float) -> void:
	if current_target == null:
		return
		
	if not is_instance_valid(current_target):
		clear_target()
		return
		
	# Distance check
	if player.global_position.distance_to(current_target.global_position) > break_range:
		clear_target()
		return
		
	# Optional: Line of sight break check (with a timer so it doesn't break instantly on small pillars)
	# For now, just keep lock as long as they are in range.
	
	# Update visual reticle position (floating above the enemy)
	reticle.global_position = current_target.global_position + Vector3(0, 2.0, 0)
