extends Area3D

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player") and body.has_method("set_snow_penalty"):
		body.set_snow_penalty(true)
		print("Игрок зашел в глубокий снег: бег заблокирован.")

func _on_body_exited(body: Node3D) -> void:
	if body.is_in_group("player") and body.has_method("set_snow_penalty"):
		body.set_snow_penalty(false)
		print("Игрок вышел из снега: бег снова доступен.")
