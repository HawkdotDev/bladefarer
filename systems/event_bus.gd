extends Node

# Global Signals for Decoupled Systems Communication
@warning_ignore("unused_signal")
signal player_noise_created(pos: Vector3, noise_type: String)
@warning_ignore("unused_signal")
signal ally_alerted(sender: Node3D, target_pos: Vector3, alert_radius: float)

@warning_ignore("unused_signal")
signal player_health_changed(current: float, maximum: float)
@warning_ignore("unused_signal")
signal player_stamina_changed(current: float, maximum: float)
