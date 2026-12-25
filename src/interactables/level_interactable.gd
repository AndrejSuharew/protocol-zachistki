extends Area3D

enum ActionType {
	SEARCH_KEY,
	SOUTH_BOUNDARY,
	LADDER_DOWN_BREAKABLE,
	LADDER_UP,
	FINAL_TOWER
}

@export var action_type: ActionType = ActionType.SEARCH_KEY
@export var target_node_path: NodePath
@export var teleport_pos: Vector3 = Vector3.ZERO
@export var has_key: bool = false
@export_file("*.tscn") var next_level_path: String = ""

var used: bool = false

func _ready() -> void:
	collision_layer = 32
	collision_mask = 4
	if action_type == ActionType.SOUTH_BOUNDARY:
		body_entered.connect(_on_boundary_entered)

func interact(player: CharacterBody3D) -> void:
	if used and action_type != ActionType.LADDER_UP:
		return

	match action_type:
		ActionType.SEARCH_KEY:
			used = true
			if has_key:
				print("Вот и ключ! Дверь на мостик теперь можно открыть.")
				var door := get_node_or_null(target_node_path)
				if door:
					door.set("is_locked", false)
			else:
				print("Здесь пусто. Нужно поискать в другом месте...")

		ActionType.LADDER_DOWN_BREAKABLE:
			used = true
			player.global_position = teleport_pos
			print("Вы спустились вниз, но старая лестница обрушилась!")
			var ladder_mesh := get_node_or_null(target_node_path) as Node3D
			if ladder_mesh:
				ladder_mesh.visible = false

		ActionType.LADDER_UP:
			player.global_position = teleport_pos
			print("Вы поднялись по лестнице на верхний уровень.")

		ActionType.FINAL_TOWER:
			used = true
			_play_ending_sequence(player)

func _on_boundary_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		print("Станция в другой стороне!")
		if body.has_method("apply_stun"):
			body.apply_stun(0.35, Vector3(0, 0, -8.0))

# ==============================================================================
# ФИНАЛЬНАЯ КАТ-СЦЕНА: РЕМОНТ ВЫШКИ -> TIME SKIP -> КПК ("ПРОТОКОЛ ЭНИГМА")
# ==============================================================================
func _play_ending_sequence(player: CharacterBody3D) -> void:
	# Блокируем управление игроком на время кат-сцены
	player.is_stunned = true
	player.velocity = Vector3.ZERO

	# Создаем UI-оверлей для затемнения и интерфейса КПК
	var ui := CanvasLayer.new()
	ui.layer = 100
	get_tree().root.add_child(ui)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.0, 0.0, 0.0, 0.0)
	ui.add_child(bg)

	var pda_panel := PanelContainer.new()
	pda_panel.set_anchors_preset(Control.PRESET_CENTER)
	pda_panel.custom_minimum_size = Vector2(560, 240)
	pda_panel.position -= pda_panel.custom_minimum_size / 2.0
	pda_panel.visible = false
	ui.add_child(pda_panel)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	pda_panel.add_child(vbox)

	var header := Label.new()
	header.text = "[ КПК ДМИТРИЯ — ВХОДЯЩИЙ СИГНАЛ ]"
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.modulate = Color(0.4, 0.85, 1.0)
	header.add_theme_font_size_override("font_size", 20)
	vbox.add_child(header)

	var alert_label := Label.new()
	alert_label.text = "\nВНИМАНИЕ:\nИНИЦИИРОВАН ПРОТОКОЛ ЭНИГМА\n"
	alert_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	alert_label.modulate = Color(1.0, 0.25, 0.25)
	alert_label.add_theme_font_size_override("font_size", 26)
	vbox.add_child(alert_label)

	var status_label := Label.new()
	status_label.text = "Антенна связи восстановлена. Уровень 1 завершён."
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.modulate = Color(0.85, 0.9, 0.95)
	status_label.add_theme_font_size_override("font_size", 16)
	vbox.add_child(status_label)

	# 1. Игрок начинает ремонт (плавное затемнение экрана — Time Skip)
	print("Дмитрий приступает к ремонту антенны связи...")
	var tween := create_tween()
	tween.tween_property(bg, "color:a", 1.0, 1.5)
	await tween.finished

	# 2. Включаем маяк на верхушке вышки (сигнал восстановлен)
	var tower := get_parent().get_node_or_null("TelecomTower_Complete")
	if tower:
		var beacon := tower.get_node_or_null("TowerBeaconLight") as OmniLight3D
		if beacon:
			beacon.visible = true

	await get_tree().create_timer(1.0).timeout

	# 3. Выводим сообщение на экран КПК
	pda_panel.visible = true
	await get_tree().create_timer(4.5).timeout

	# 4. Завершаем уровень и возвращаемся в меню (или переходим на Уровень 2)
	ui.queue_free()
	if player.has_method("complete_level"):
		player.complete_level(next_level_path)
