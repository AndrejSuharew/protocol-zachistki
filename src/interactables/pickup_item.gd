extends Area3D

enum ItemType { ASSAULT_REVOLVER, REVOLVER_AMMO, MED_GEL }

@export var item_type: ItemType = ItemType.MED_GEL
@export var amount: int = 1 # Количество патронов или шприцов

func _process(delta: float) -> void:
	# Легкое вращение предмета для заметности на уровне
	rotate_y(1.5 * delta)

func interact(player_node: CharacterBody3D) -> void:
	var weapon_manager = player_node.get_node_or_null("Visuals/WeaponHand")
	if weapon_manager == null:
		return
	
	match item_type:
		ItemType.ASSAULT_REVOLVER:
			# Разблокируем штурмовой револьвер (по ТЗ он полностью заряжен: 5 + 10)
			weapon_manager.weapons_data[weapon_manager.WeaponID.ASSAULT_REVOLVER]["unlocked"] = true
			weapon_manager.weapons_data[weapon_manager.WeaponID.ASSAULT_REVOLVER]["current_mag"] = 5
			weapon_manager.weapons_data[weapon_manager.WeaponID.ASSAULT_REVOLVER]["reserve_ammo"] = 10
			print("Подобрано новое оружие: Штурмовой револьвер! (Клавиша 2)")
			queue_free()
			
		ItemType.REVOLVER_AMMO:
			weapon_manager.add_ammo(weapon_manager.WeaponID.ASSAULT_REVOLVER, amount)
			queue_free()
			
		ItemType.MED_GEL:
			weapon_manager.add_ammo(weapon_manager.WeaponID.MED_INJECTOR, amount)
			print("Подобран медицинский гель (+", amount, " заряд инъектора)")
			queue_free()
