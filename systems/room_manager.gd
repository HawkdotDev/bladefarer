extends Node

signal transition_started(from_room: String, to_room: String)
signal transition_completed(room: String)

var current_room: String = ""

func transition_to_room(target_scene_path: String) -> void:
	var old_room = current_room
	current_room = target_scene_path
	transition_started.emit(old_room, current_room)
	
	# Transition rooms via Godot's scene tree changer
	get_tree().change_scene_to_file(target_scene_path)
	
	transition_completed.emit(current_room)
