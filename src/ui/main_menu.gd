extends Control

# Путь к сцене первого уровня (проверьте точное имя вашего файла!)
@export_file("*.tscn") var first_level_scene: String = "res://src/levels/level_1.tscn"

@export_group("UI References")
@export var start_button: Button
@export var settings_button: Button
@export var quit_button: Button
@export var settings_panel: PanelContainer
@export var volume_slider: HSlider
@export var fullscreen_check: CheckButton
@export var close_settings_button: Button

func _ready() -> void:
	# Убеждаемся, что игра снята с паузы и курсор мыши виден
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	
	settings_panel.visible = false
	
	# Подключаем сигналы кнопок
	start_button.pressed.connect(_on_start_pressed)
	settings_button.pressed.connect(_on_settings_pressed)
	quit_button.pressed.connect(_on_quit_pressed)
	close_settings_button.pressed.connect(_on_close_settings_pressed)
	
	# Подключаем настройки звука и экрана
	volume_slider.value_changed.connect(_on_volume_changed)
	fullscreen_check.toggled.connect(_on_fullscreen_toggled)
	
	# Синхронизируем состояние чекбокса с текущим режимом окна
	var current_mode := DisplayServer.window_get_mode()
	fullscreen_check.button_pressed = (current_mode == DisplayServer.WINDOW_MODE_FULLSCREEN)

func _on_start_pressed() -> void:
	if ResourceLoader.exists(first_level_scene):
		get_tree().change_scene_to_file(first_level_scene)
	else:
		print("Ошибка: сцена уровня не найдена по пути ", first_level_scene)

func _on_settings_pressed() -> void:
	settings_panel.visible = true

func _on_close_settings_pressed() -> void:
	settings_panel.visible = false

func _on_volume_changed(value: float) -> void:
	# Переводим линейное значение слайдера (0..1) в децибелы для шины Master
	var master_bus := AudioServer.get_bus_index("Master")
	AudioServer.set_bus_volume_db(master_bus, linear_to_db(value))
	AudioServer.set_bus_mute(master_bus, value <= 0.01)

func _on_fullscreen_toggled(toggled_on: bool) -> void:
	if toggled_on:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)

func _on_quit_pressed() -> void:
	get_tree().quit()
