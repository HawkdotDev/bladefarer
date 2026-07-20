extends CanvasLayer

@onready var health_bar: ProgressBar = $Control/BottomLeft/HBoxContainer/VBoxContainer/HealthBar
@onready var stamina_bar: ProgressBar = $Control/BottomLeft/HBoxContainer/VBoxContainer/StaminaBar

func _ready() -> void:
	# Connect to EventBus safely
	if EventBus.has_signal("player_health_changed"):
		EventBus.player_health_changed.connect(_on_health_changed)
	if EventBus.has_signal("player_stamina_changed"):
		EventBus.player_stamina_changed.connect(_on_stamina_changed)

func _on_health_changed(current: float, maximum: float) -> void:
	if health_bar:
		health_bar.max_value = maximum
		health_bar.value = current

func _on_stamina_changed(current: float, maximum: float) -> void:
	if stamina_bar:
		stamina_bar.max_value = maximum
		stamina_bar.value = current
