extends Marker3D

# Перечисление доступных предметов для Уровня 1
enum WeaponID { LASER_PISTOL, ASSAULT_REVOLVER, MED_INJECTOR }

# База данных характеристик из дизайн-документа
var weapons_data := {
	WeaponID.LASER_PISTOL: {
		"name": "Лазерный пистолет",
		"unlocked": true,
		"damage": 30,
		"mag_size": 8,
		"current_mag": 8,
		"reserve_ammo": -1, # -1 означает бесконечный боезапас
		"fire_delay": 0.12, # Скорострельность равна скорости нажатия
		"laser_color": Color(0.1, 0.5, 1.0), # Синий луч
		"has_laser": true
	},
	WeaponID.ASSAULT_REVOLVER: {
		"name": "Штурмовой револьвер",
		"unlocked": false, # Игрок найдет его позже на уровне
		"damage": 90,
		"mag_size": 5,
		"current_mag": 5,
		"reserve_ammo": 10,
		"fire_delay": 0.2, # Задержка 200 мс на передергивание затвора
		"laser_color": Color(1.0, 0.15, 0.15), # Красный луч
		"has_laser": true
	},
	WeaponID.MED_INJECTOR: {
		"name": "Медицинский инъектор",
		"unlocked": true,
		"heal_amount": 80,
		"mag_size": 1,
		"current_mag": 1,
		"reserve_ammo": 2,
		"fire_delay": 0.5,
		"laser_color": Color.TRANSPARENT,
		"has_laser": false
	}
}

var current_weapon: WeaponID = WeaponID.LASER_PISTOL
var is_busy: bool = false # Блокировка во время смены оружия, перезарядки или затвора

@export var player: CharacterBody3D
@export var laser_ray: RayCast3D
@export var laser_beam: MeshInstance3D
@export var action_timer: Timer

func _ready() -> void:
	action_timer.timeout.connect(_on_action_timer_timeout)
	equip_weapon(WeaponID.LASER_PISTOL, true)

func _process(_delta: float) -> void:
	update_laser_visual()
	handle_input()

func handle_input() -> void:
	# Переключение слотов (клавиши 1, 2, 3)
	if Input.is_action_just_pressed("weapon_1"):
		equip_weapon(WeaponID.LASER_PISTOL)
	elif Input.is_action_just_pressed("weapon_2"):
		equip_weapon(WeaponID.ASSAULT_REVOLVER)
	elif Input.is_action_just_pressed("weapon_3"):
		equip_weapon(WeaponID.MED_INJECTOR)
	
	# Перезарядка (клавиша R)
	if Input.is_action_just_pressed("reload") and not is_busy:
		reload_weapon()
	
	# Выстрел или укол (ЛКМ) — запрещено в режиме бега (походном режиме)
	if Input.is_action_just_pressed("shoot") and not is_busy and player.can_shoot():
		use_weapon()

func equip_weapon(new_weapon: WeaponID, instant: bool = false) -> void:
	if not weapons_data[new_weapon]["unlocked"]:
		print("Оружие еще не найдено!")
		return
	if new_weapon == current_weapon and not instant:
		return
	
	current_weapon = new_weapon
	var data = weapons_data[current_weapon]
	
	# Настраиваем цвет и видимость лазера
	laser_beam.visible = data["has_laser"]
	if data["has_laser"]:
		var mat := laser_beam.material_override as StandardMaterial3D
		if mat == null:
			mat = StandardMaterial3D.new()
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			laser_beam.material_override = mat
		mat.albedo_color = data["laser_color"]
	
	# Задержка на смену оружия (убрать одно, достать другое)
	if not instant:
		is_busy = true
		action_timer.start(0.4)
		print("Смена на: ", data["name"])

func use_weapon() -> void:
	var data = weapons_data[current_weapon]
		# Оповещаем врагов в радиусе 15 метров о выстреле
	get_tree().call_group("enemies", "hear_gunshot", player.global_position, 15.0)
	
	# Логика медицинского инъектора
	if current_weapon == WeaponID.MED_INJECTOR:
		if data["current_mag"] > 0 and player.current_health < player.max_health:
			data["current_mag"] -= 1
			player.heal(data["heal_amount"])
			start_cooldown(data["fire_delay"])
			# Автоматически заряжаем следующий шприц из запаса, если он есть
			if data["reserve_ammo"] > 0:
				reload_weapon()
		else:
			print("Нет шприцов или здоровье полное")
		return
	
	# Логика огнестрельного оружия
	if data["current_mag"] <= 0:
		print("Щелк! Магазин пуст (нажмите R)")
		return
	
	data["current_mag"] -= 1
	start_cooldown(data["fire_delay"])
	
	# Проверка попадания по лучу лазера
	if laser_ray.is_colliding():
		var target = laser_ray.get_collider()
		print("Попадание в: ", target.name, " | Урон: ", data["damage"])
		if target.has_method("take_damage"):
			target.take_damage(data["damage"])
	
	print(data["name"], " | Патроны: ", data["current_mag"], "/", data["reserve_ammo"])

func reload_weapon() -> void:
	var data = weapons_data[current_weapon]
	if data["current_mag"] == data["mag_size"]:
		return
	if data["reserve_ammo"] == 0:
		print("Нет запасных патронов!")
		return
	
	is_busy = true
	action_timer.start(0.8) # Время перезарядки
	
	if data["reserve_ammo"] == -1:
		data["current_mag"] = data["mag_size"]
	else:
		var needed: int = data["mag_size"] - data["current_mag"]
		var to_load: int = min(needed, data["reserve_ammo"])
		data["current_mag"] += to_load
		data["reserve_ammo"] -= to_load
	
	print("Перезарядка завершена: ", data["current_mag"], "/", data["reserve_ammo"])

func update_laser_visual() -> void:
	# Луч скрывается во время бега или перезарядки
	var data = weapons_data[current_weapon]
	if not data["has_laser"] or not player.can_shoot() or is_busy:
		laser_beam.visible = false
		return
	
	laser_beam.visible = true
	var distance := 25.0
	if laser_ray.is_colliding():
		distance = global_position.distance_to(laser_ray.get_collision_point())
	
	# Растягиваем цилиндр лазера ровно до точки столкновения
	laser_beam.scale.y = distance
	laser_beam.rotation_degrees.x = 90.0
	laser_beam.position = Vector3(0, 0, -distance / 2.0)

func start_cooldown(time: float) -> void:
	is_busy = true
	action_timer.start(time)

func _on_action_timer_timeout() -> void:
	is_busy = false

func add_ammo(weapon_id: WeaponID, amount: int) -> void:
	if weapons_data.has(weapon_id):
		weapons_data[weapon_id]["unlocked"] = true
		if weapons_data[weapon_id]["reserve_ammo"] != -1:
			weapons_data[weapon_id]["reserve_ammo"] += amount
			print("Получены патроны для ", weapons_data[weapon_id]["name"], ": +", amount)
