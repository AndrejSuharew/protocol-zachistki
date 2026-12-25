extends CanvasLayer

@export var player: CharacterBody3D

@export var health_label: Label
@export var objective_panel: PanelContainer
@export var objective_label: Label

func _ready() -> void:
	objective_panel.visible = false # Изначально окно цели скрыто
	if player:
		update_health_display(player.current_health, player.max_health)

func _process(_delta: float) -> void:
	# Показ/скрытие окна цели по нажатию Tab (действие show_objective)
	if Input.is_action_just_pressed("show_objective"):
		objective_panel.visible = not objective_panel.visible
	
	# Обновление статуса здоровья в реальном времени
	if player:
		update_health_display(player.current_health, player.max_health)

func update_health_display(current: int, maximum: int) -> void:
	var percent := (float(current) / float(maximum)) * 100.0
	
	if percent > 65.0:
		health_label.text = "FINE"
		health_label.modulate = Color(0.2, 0.9, 0.3) # Зеленый
	elif percent > 30.0:
		health_label.text = "CAUTION"
		health_label.modulate = Color(0.95, 0.8, 0.1) # Желтый
	elif percent > 0.0:
		health_label.text = "DANGER"
		health_label.modulate = Color(0.95, 0.15, 0.15) # Красный
	else:
		health_label.text = "DEAD"
		health_label.modulate = Color(0.5, 0.0, 0.0)

# Метод для смены текста цели по ходу уровня
func set_objective(new_text: String) -> void:
	objective_label.text = "Цель: " + new_text
	objective_panel.visible = true
