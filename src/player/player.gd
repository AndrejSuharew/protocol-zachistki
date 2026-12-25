extends CharacterBody3D

signal died
signal level_completed

@export_group("Movement")
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
@export var walk_speed: float = 5.0
@export var sprint_multiplier: float = 1.25 # Ускорение на 25% в походном режиме
@export var rotation_speed: float = 15.0
@export var anim_player: AnimationPlayer
@export var idle_anim: StringName = &"Idle"
@export var walk_anim: StringName = &"Walking"
@export var run_anim: StringName = &"Running"
@export var aim_anim: StringName = &"Pistol_Aim"
@export var death_anim: StringName = &"Dying"

@export_group("Health")
@export var max_health: int = 100
var current_health: int = 100

# Состояния игрока из дизайн-документа
enum State { COMBAT, SPRINT }
var current_state: State = State.COMBAT
var can_sprint: bool = true # Станет false, когда игрок зайдет в глубокий снег
var is_stunned: bool = false
var is_dead: bool = false
var knockback_velocity: Vector3 = Vector3.ZERO
var external_wind_force: Vector3 = Vector3.ZERO

@onready var visuals: Node3D = $Visuals
@onready var camera: Camera3D = $CameraPivot/Camera3D

func _ready() -> void:
	current_health = max_health
	add_to_group("player") # Полезно для триггеров конца уровня и врагов

func _physics_process(delta: float) -> void:
	if is_dead:
		return

	# Применяем гравитацию, если игрок не на полу
	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = 0.0

	if is_stunned:
		velocity.x = knockback_velocity.x
		velocity.z = knockback_velocity.z
		knockback_velocity = knockback_velocity.move_toward(Vector3.ZERO, 20.0 * delta)
		move_and_slide()
		return
	
	handle_state()
	handle_movement(delta)
	handle_aiming(delta)
	move_and_slide()
	move_and_slide()
	update_animations()

func update_animations() -> void:
	if not anim_player:
		return

	if is_dead:
		if anim_player.has_animation(death_anim) and anim_player.current_animation != death_anim:
			anim_player.play(death_anim)
		return

	var horizontal_speed := Vector2(velocity.x, velocity.z).length()
	var target_anim := idle_anim

	if horizontal_speed > 0.25:
		target_anim = run_anim if horizontal_speed > walk_speed + 0.5 else walk_anim
	elif Input.is_action_pressed("aim") and anim_player.has_animation(aim_anim):
		target_anim = aim_anim

	if anim_player.has_animation(target_anim) and anim_player.current_animation != target_anim:
		anim_player.play(target_anim, 0.18)

func handle_state() -> void:
	var is_moving = Input.get_vector("move_left", "move_right", "move_up", "move_down").length() > 0
	if Input.is_action_pressed("sprint") and is_moving and can_sprint:
		current_state = State.SPRINT
	else:
		current_state = State.COMBAT

func handle_movement(delta: float) -> void:
	var input_dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var direction := Vector3(input_dir.x, 0, input_dir.y).normalized()
	
	var current_speed := walk_speed
	if current_state == State.SPRINT:
		current_speed *= sprint_multiplier
	
	if direction:
		velocity.x = direction.x * current_speed + external_wind_force.x
		velocity.z = direction.z * current_speed + external_wind_force.z
	else:
		velocity.x = move_toward(velocity.x, 0, walk_speed) + external_wind_force.x
		velocity.z = move_toward(velocity.z, 0, walk_speed) + external_wind_force.z

func handle_aiming(delta: float) -> void:
	if current_state == State.SPRINT and velocity.length() > 0.1:
		var target_angle := atan2(-velocity.x, -velocity.z)
		visuals.rotation.y = lerp_angle(visuals.rotation.y, target_angle, rotation_speed * delta)
		return
	
	var mouse_pos := get_viewport().get_mouse_position()
	var ray_origin := camera.project_ray_origin(mouse_pos)
	var ray_dir := camera.project_ray_normal(mouse_pos)
	
	var aim_plane := Plane(Vector3.UP, global_position.y + 1.0)
	var intersection = aim_plane.intersects_ray(ray_origin, ray_dir)
	
	if intersection:
		var look_target := Vector3(intersection.x, visuals.global_position.y, intersection.z)
		var target_transform := visuals.global_transform.looking_at(look_target, Vector3.UP)
		visuals.global_transform = visuals.global_transform.interpolate_with(target_transform, rotation_speed * delta)

func can_shoot() -> bool:
	return current_state == State.COMBAT and not is_dead and not is_stunned

func take_damage(amount: int) -> void:
	if is_dead:
		return
		
	current_health = clamp(current_health - amount, 0, max_health)
	print("Игрок получил урон: ", amount, " | Текущее ХП: ", current_health)
	
	if current_health <= 0:
		die()

func die() -> void:
	if is_dead:
		return
	is_dead = true
	is_stunned = false
	velocity = Vector3.ZERO
	
	# Визуально укладываем модель игрока на пол (заглушка до добавления анимации смерти)
	visuals.rotation.x = deg_to_rad(90)
	
	print("Игрок погиб! Перезапуск уровня...")
	died.emit()
	
	# Ждем 1.5 секунды и перезагружаем текущую сцену
	await get_tree().create_timer(1.5).timeout
	get_tree().reload_current_scene()

func complete_level(next_scene_path: String = "") -> void:
	if is_dead:
		return
	
	print("Уровень пройден!")
	level_completed.emit()
	
	if next_scene_path != "" and ResourceLoader.exists(next_scene_path):
		get_tree().change_scene_to_file(next_scene_path)
	else:
		# Если следующий уровень еще не создан — возвращаем в главное меню
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		get_tree().change_scene_to_file("res://src/ui/main_menu.tscn") # Укажите ваш путь к главному меню

func heal(amount: int) -> void:
	if is_dead:
		return
	current_health = clamp(current_health + amount, 0, max_health)
	print("Игрок вылечился на: ", amount, " | Текущее ХП: ", current_health)

func apply_stun(duration: float, push_force: Vector3) -> void:
	if is_dead:
		return
	is_stunned = true
	knockback_velocity = push_force
	await get_tree().create_timer(duration).timeout
	is_stunned = false

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact") and not is_stunned and not is_dead:
		var interact_area := $Visuals/InteractArea as Area3D
		for body in interact_area.get_overlapping_areas():
			if body.has_method("interact"):
				body.interact(self)
				break

func set_snow_penalty(in_snow: bool) -> void:
	can_sprint = not in_snow
	if in_snow and current_state == State.SPRINT:
		current_state = State.COMBAT
