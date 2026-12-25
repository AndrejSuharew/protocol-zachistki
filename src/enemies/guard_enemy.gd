extends CharacterBody3D

enum State { IDLE, PATROL, INVESTIGATE, COMBAT, DEAD }
enum WeaponType { REVOLVER, SHOTGUN }

@export_group("Guard Config")
@export var has_body_armor: bool = false # False = 115 ХП, True = 165 ХП
@export var weapon_type: WeaponType = WeaponType.REVOLVER
@export var initial_state: State = State.PATROL
@export var patrol_points: Array[Node3D] = []

@export_group("Node References")
@export var nav_agent: NavigationAgent3D
@export var visuals: Node3D
@export var eye_glow: SpotLight3D
@export var vision_ray: RayCast3D
@export var aim_laser: MeshInstance3D
@export var aim_flashlight: SpotLight3D
@export var body_collider: CollisionShape3D
@export var loot_zone: Area3D

var max_health: int = 115
var current_health: int
var move_speed: float = 2.2 # Всегда передвигается довольно медленно
var vision_range: float = 14.0 # Видит довольно далеко
var vision_angle: float = 60.0

var current_state: State
var spawn_position: Vector3
var spawn_rotation: float
var current_patrol_idx: int = 0
var investigate_target: Vector3
var is_aiming: bool = false
var is_looted: bool = false
var player: CharacterBody3D = null

func _ready() -> void:
	max_health = 165 if has_body_armor else 115
	current_health = max_health
	current_state = initial_state
	spawn_position = global_position
	spawn_rotation = visuals.rotation.y
	
	aim_laser.visible = false
	aim_flashlight.visible = false
	loot_zone.monitorable = false
	
	await get_tree().process_frame
	player = get_tree().get_first_node_in_group("player")
	eye_glow.visible = (current_state != State.IDLE)

func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= 9.8 * delta
	if current_state == State.DEAD:
		return
	
	if current_state != State.IDLE and current_state != State.COMBAT:
		if can_see_player():
			enter_combat()
	
	match current_state:
		State.IDLE:
			velocity = Vector3.ZERO
		State.PATROL:
			process_patrol(delta)
		State.INVESTIGATE:
			process_investigate(delta)
		State.COMBAT:
			process_combat(delta)
	
	move_and_slide()

func process_patrol(delta: float) -> void:
	if patrol_points.is_empty():
		velocity = Vector3.ZERO
		return
	var target_pos := patrol_points[current_patrol_idx].global_position
	move_towards(target_pos, move_speed, delta)
	if global_position.distance_to(target_pos) < 0.8:
		current_patrol_idx = (current_patrol_idx + 1) % patrol_points.size()

func process_investigate(delta: float) -> void:
	move_towards(investigate_target, move_speed, delta)
	if global_position.distance_to(investigate_target) < 1.2:
		if can_see_player(true):
			enter_combat()
		else:
			investigate_target = spawn_position
			if global_position.distance_to(spawn_position) < 1.0:
				current_state = initial_state
				visuals.rotation.y = spawn_rotation
				eye_glow.visible = (current_state != State.IDLE)

func process_combat(delta: float) -> void:
	if player == null or is_aiming:
		return
	
	var dist := global_position.distance_to(player.global_position)
	# Охранник держит дистанцию и начинает прицеливание, если видит игрока
	if dist <= vision_range and can_see_player(true):
		perform_ranged_attack()
	else:
		move_towards(player.global_position, move_speed, delta)

func perform_ranged_attack() -> void:
	is_aiming = true
	velocity = Vector3.ZERO
	
	# Поворачиваемся к игроку и берем оружие в две руки
	var aim_target := Vector3(player.global_position.x, visuals.global_position.y, player.global_position.z)
	visuals.look_at(aim_target, Vector3.UP)
	
	# Включаем лазерную указку или фонарик для предупреждения игрока
	var attack_dist := 14.0
	if weapon_type == WeaponType.REVOLVER:
		aim_laser.visible = true
		aim_laser.scale.y = attack_dist
		aim_laser.rotation_degrees.x = 90.0
		aim_laser.position = Vector3(0, 1.1, -attack_dist / 2.0)
	else:
		aim_flashlight.visible = true
	
	# Задержка прицеливания (игрок видит луч и может уйти за укрытие)
	await get_tree().create_timer(0.85).timeout
	
	if current_state == State.DEAD:
		return
	
	# Выстрел: проверяем, находится ли игрок все еще на линии огня
	vision_ray.target_position = Vector3(0, 0, -attack_dist)
	vision_ray.force_raycast_update()
	if vision_ray.is_colliding() and vision_ray.get_collider() == player:
		if player.has_method("take_damage"):
			player.take_damage(80) # Урон 80 вне зависимости от оружия по ТЗ
	
	# Опускаем оружие и выключаем подсветку
	aim_laser.visible = false
	aim_flashlight.visible = false
	
	# Пауза перед следующим действием
	await get_tree().create_timer(1.0).timeout
		# Вызываем синих безумцев с обрыва при первом выстреле охранника (Секция 5)
	for climber in get_tree().get_nodes_in_group("cliff_climbers"):
		if climber.has_method("trigger_cliff_climb"):
			var landing := Vector3(21.5, 0.2, climber.global_position.z)
			climber.trigger_cliff_climb(landing)
	is_aiming = false

func move_towards(target: Vector3, speed: float, delta: float) -> void:
	nav_agent.target_position = target
	var next_pos := nav_agent.get_next_path_position()
	var dir := (next_pos - global_position).normalized()
	dir.y = 0
	if dir.length() > 0.01:
		velocity.x = dir.x * speed
		velocity.z = dir.z * speed
		var target_transform := visuals.global_transform.looking_at(global_position + dir, Vector3.UP)
		visuals.global_transform = visuals.global_transform.interpolate_with(target_transform, 10.0 * delta)
	else:
		velocity.x = 0.0
		velocity.z = 0.0

func can_see_player(ignore_angle: bool = false) -> bool:
	if player == null:
		return false
	var to_player := player.global_position - global_position
	to_player.y = 0
	if to_player.length() > vision_range:
		return false
	if not ignore_angle:
		var forward := -visuals.global_transform.basis.z
		if rad_to_deg(forward.angle_to(to_player.normalized())) > vision_angle / 2.0:
			return false
	# Используем vision_ray.to_local, чтобы поворот Visuals не сбивал луч!
	vision_ray.target_position = vision_ray.to_local(player.global_position + Vector3(0, 1.0, 0))
	vision_ray.force_raycast_update()
	if vision_ray.is_colliding() and vision_ray.get_collider() != player:
		return false
	return true

func hear_gunshot(sound_pos: Vector3, max_hear_dist: float) -> void:
	if current_state == State.COMBAT or current_state == State.DEAD:
		return
	if global_position.distance_to(sound_pos) <= max_hear_dist:
		investigate_target = sound_pos
		current_state = State.INVESTIGATE
		eye_glow.visible = true

func enter_combat() -> void:
	current_state = State.COMBAT
	eye_glow.visible = true

func take_damage(amount: int) -> void:
	if current_state == State.DEAD:
		return
	var final_damage := amount * 2 if current_state == State.IDLE else amount
	current_health -= final_damage
	print("Охранник получил урон: ", final_damage, " | Осталось ХП: ", current_health)
	
	if current_health <= 0:
		die()
	elif current_state != State.COMBAT:
		enter_combat()

func die() -> void:
	current_state = State.DEAD
	velocity = Vector3.ZERO
	eye_glow.visible = false
	aim_laser.visible = false
	aim_flashlight.visible = false
	
	# Отключаем коллизию живого врага и кладем модель на пол (имитация трупа)
	body_collider.disabled = true
	visuals.rotation_degrees.x = 90.0
	visuals.position.y = 0.3
	
	# Включаем зону обыска трупа
	loot_zone.monitorable = true
	print("Охранник мертв. Подойдите и нажмите E для обыска.")
