extends Area3D

# Направление и сила ветра (например, X = -5.5 дует влево сильнее скорости ходьбы 5.0, но слабее бега 6.25)
@export var wind_vector: Vector3 = Vector3(-5.5, 0, 0)

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		body.external_wind_force = wind_vector
		print("Попадание в сильный порыв метели!")

func _on_body_exited(body: Node3D) -> void:
	if body.is_in_group("player"):
		body.external_wind_force = Vector3.ZERO
