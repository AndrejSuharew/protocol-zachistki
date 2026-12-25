extends Area3D

@export var push_direction: Vector3 = Vector3(0, 0, 14.0) # Направление и сила порыва к двери
@export var impact_damage: int = 60
var triggered: bool = false

func _ready() -> void:
	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node3D) -> void:
	if triggered:
		return
	if body.is_in_group("player"):
		triggered = true
		body.external_wind_force = Vector3.ZERO
		# Отнимаем управление на 0.6 сек и сносим игрока в дверь
		if body.has_method("apply_stun"):
			body.apply_stun(0.6, push_direction)
		await get_tree().create_timer(0.55).timeout
		if body.has_method("take_damage"):
			body.take_damage(impact_damage) # Снимает 60 ХП -> статус падает до CAUTION
		print("Метель впечатала игрока в дверь (-60 ХП)! Используйте медицинский инъектор (клавиша 3 -> ЛКМ).")
