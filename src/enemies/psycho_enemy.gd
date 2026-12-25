extends CharacterBody3D

enum State { IDLE, PATROL, INVESTIGATE, COMBAT }

@export_group("Stats")
@export var max_health: int = 85
@export var move_speed: float = 3.8
@export var dash_speed: float = 11.0
@export var damage: int = 40

@export_group("AI Settings")
@export var initial_state: State = State.PATROL
@export var vision_range: float = 7.0
@export var vision_angle: float = 70.0
@export var patrol_points: Array[Node3D] = []
@export var is_on_catwalk: bool = false
@export var is_cliff_climber: bool = false # True для 2 "синих" безумцев на обрыве
var is_climbing: bool = false

var current_health: int
var current_state: State
var spawn_position: Vector3
var spawn_rotation: float
var current_patrol_idx: int = 0
var investigate_target: Vector3
var is_attacking: bool = false
var is_jumping_down: bool = false
var is_stunned: bool = false
var player: CharacterBody3D = null

@export var nav_agent: NavigationAgent3D
@export var visuals: Node3D
@export var eye_glow: SpotLight3D
@export var vision_ray: RayCast3D

func _ready() -> void:
	current_health = max_health
	current_state = initial_state
	spawn_position = global_position
	spawn_rotation = visuals.rotation.y
	if is_cliff_climber:
		visible = false
		set_physics_process(false)
		# Красим капсулу в синий цвет согласно схеме ТЗ
		var body_mesh := visuals.get_node_or_null("BodyMesh") as MeshInstance3D
		if body_mesh:
			var blue_mat := StandardMaterial3D.new()
			blue_mat.albedo_color = Color(0.15, 0.45, 0.95)
			body_mesh.material_override = blue_mat

	await get_tree().process_frame
	player = get_tree().get_first_node_in_group("player")
	if player == null:
		player = get_parent().get_node_or_null("Player")

	eye_glow.visible = (current_state != State.IDLE)

func _physics_process(delta: float) -> void:
	if current_health <= 0:
		return

	if not is_on_floor():
		velocity.y -= 9.8 * delta
	elif not is_jumping_down:
		velocity.y = 0.0

	if is_stunned or is_jumping_down:
		move_and_slide()
		return

	if current_state != State.IDLE and current_state != State.COMBAT:
		if can_see_player():
			enter_combat()

	match current_state:
		State.IDLE:
			velocity.x = 0.0
			velocity.z = 0.0
		State.PATROL:
			process_patrol(delta)
		State.INVESTIGATE:
			process_investigate(delta)
		State.COMBAT:
			process_combat(delta)

	move_and_slide()

func process_patrol(delta: float) -> void:
	if patrol_points.is_empty():
		velocity.x = 0.0
		velocity.z = 0.0
		return

	var target_pos := patrol_points[current_patrol_idx].global_position
	move_towards(target_pos, move_speed * 0.7, delta)

	var flat_dist := Vector2(global_position.x, global_position.z).distance_to(Vector2(target_pos.x, target_pos.z))
	if flat_dist < 0.9:
		current_patrol_idx = (current_patrol_idx + 1) % patrol_points.size()

func process_investigate(delta: float) -> void:
	move_towards(investigate_target, move_speed * 0.85, delta)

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
	if player == null or is_attacking:
		return

	var dist := global_position.distance_to(player.global_position)
	if dist <= 2.5:
		perform_pipe_dash()
	else:
		move_towards(player.global_position, move_speed, delta)

func perform_pipe_dash() -> void:
	is_attacking = true
	var dash_dir := (player.global_position - global_position).normalized()
	dash_dir.y = 0.0
	if dash_dir.length() > 0.01:
		visuals.look_at(global_position + dash_dir, Vector3.UP)

	velocity.x = 0.0
	velocity.z = 0.0
	await get_tree().create_timer(0.25).timeout

	velocity.x = dash_dir.x * dash_speed
	velocity.z = dash_dir.z * dash_speed
	await get_tree().create_timer(0.2).timeout
	velocity.x = 0.0
	velocity.z = 0.0

	if player and global_position.distance_to(player.global_position) <= 2.0:
		if player.has_method("take_damage"):
			player.take_damage(damage)
		if player.has_method("apply_stun"):
			player.apply_stun(0.5, dash_dir * 8.0)

	await get_tree().create_timer(0.8).timeout
	is_attacking = false

func move_towards(target: Vector3, speed: float, delta: float) -> void:
	nav_agent.target_position = target
	var next_pos := nav_agent.get_next_path_position()
	var dir := next_pos - global_position
	dir.y = 0.0

	if dir.length() > 0.05:
		dir = dir.normalized()
		velocity.x = dir.x * speed
		velocity.z = dir.z * speed
		var look_point := global_position + dir
		if not global_position.is_equal_approx(look_point):
			var target_transform := visuals.global_transform.looking_at(look_point, Vector3.UP)
			visuals.global_transform = visuals.global_transform.interpolate_with(target_transform, 10.0 * delta)
	else:
		velocity.x = 0.0
		velocity.z = 0.0

	if dir.length() > 0.05:
		dir = dir.normalized()
		velocity.x = dir.x * speed
		velocity.z = dir.z * speed
		var look_point := global_position + dir
		if not global_position.is_equal_approx(look_point):
			var target_transform := visuals.global_transform.looking_at(look_point, Vector3.UP)
			visuals.global_transform = visuals.global_transform.interpolate_with(target_transform, 10.0 * delta)
	else:
		velocity.x = 0.0
		velocity.z = 0.0

func can_see_player(ignore_angle: bool = false) -> bool:
	if player == null:
		return false

	var to_player := player.global_position - global_position
	to_player.y = 0.0
	var dist := to_player.length()

	if dist > vision_range:
		return false

	if not ignore_angle:
		var forward := -visuals.global_transform.basis.z
		var angle := rad_to_deg(forward.angle_to(to_player.normalized()))
		if angle > vision_angle / 2.0:
			return false

	vision_ray.target_position = vision_ray.to_local(player.global_position + Vector3(0, 1.0, 0))
	vision_ray.force_raycast_update()
	if vision_ray.is_colliding() and vision_ray.get_collider() != player:
		return false

	return true

func hear_gunshot(sound_pos: Vector3, max_hear_dist: float) -> void:
	if current_state == State.COMBAT or current_health <= 0:
		return
	if global_position.distance_to(sound_pos) <= max_hear_dist:
		if is_on_catwalk:
			enter_combat()
		else:
			investigate_target = sound_pos
			current_state = State.INVESTIGATE
			eye_glow.visible = true

func enter_combat() -> void:
	current_state = State.COMBAT
	eye_glow.visible = true
	if is_on_catwalk:
		jump_off_catwalk()

func jump_off_catwalk() -> void:
	is_on_catwalk = false
	is_jumping_down = true
	patrol_points.clear()

	var jump_dir := Vector3(0, 0, 1)
	if player:
		jump_dir = player.global_position - global_position
		jump_dir.y = 0.0
		if jump_dir.length() > 0.1:
			jump_dir = jump_dir.normalized()

	visuals.look_at(global_position + jump_dir, Vector3.UP)
	velocity.x = jump_dir.x * 4.2
	velocity.z = jump_dir.z * 4.2
	velocity.y = 4.5

	await get_tree().create_timer(0.25).timeout
	while not is_on_floor() and current_health > 0:
		await get_tree().physics_frame

	is_jumping_down = false
	velocity = Vector3.ZERO

	if current_health <= 0:
		return

	print(name, " спрыгнул с мостика (-20 HP) и оглушен на 3 секунды!")
	take_damage(20)
	if current_health <= 0:
		return

	is_stunned = true
	visuals.rotation_degrees.x = 35.0
	await get_tree().create_timer(3.0).timeout
	visuals.rotation_degrees.x = 0.0
	is_stunned = false

func take_damage(amount: int) -> void:
	var final_damage := amount
	if current_state == State.IDLE:
		final_damage *= 2
		print("КРИТИЧЕСКИЙ УРОН ПО СПЯЩЕМУ ВРАГУ! x2")

	current_health -= final_damage
	print("Псих получил урон: ", final_damage, " | Осталось ХП: ", current_health)

	if current_health <= 0:
		queue_free()
	elif current_state != State.COMBAT:
		enter_combat()

func trigger_cliff_climb(target_pos: Vector3) -> void:
	if not is_cliff_climber or is_climbing:
		return
	is_climbing = true

	# Ждём 5 секунд после первого выстрела охранников (по ТЗ)
	await get_tree().create_timer(5.0).timeout
	if not is_inside_tree():
		return

	# Появляемся на краю обрыва и забираемся на тропу (1.2 сек)
	visible = true
	set_physics_process(true)
	is_stunned = true

	var start_pos := target_pos + Vector3(2.5, -2.5, 0.0)
	global_position = start_pos
	visuals.look_at(target_pos, Vector3.UP)

	var tween := create_tween()
	tween.tween_property(self, "global_position", target_pos, 1.2).set_trans(Tween.TRANS_SINE)
	await tween.finished

	# 5 секунд встают на ноги после подъёма (по ТЗ)
	print(name, " забрался по обрыву на ледорубах! Встаёт на ноги (5 сек)...")
	visuals.rotation_degrees.x = 40.0
	await get_tree().create_timer(5.0).timeout
	visuals.rotation_degrees.x = 0.0

	is_stunned = false
	is_climbing = false
	enter_combat()
