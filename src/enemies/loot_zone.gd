extends Area3D

@onready var guard: CharacterBody3D = owner

func interact(player_node: CharacterBody3D) -> void:
	if guard.is_looted:
		print("Труп уже обыскан.")
		return
	
	guard.is_looted = true
	monitorable = false # Отключаем повторный обыск
	
	var weapon_manager = player_node.get_node("Visuals/WeaponHand")
	if weapon_manager and weapon_manager.has_method("add_ammo"):
		# По ТЗ: получаем 2 патрона от используемого им оружия (револьвера)
		weapon_manager.add_ammo(weapon_manager.WeaponID.ASSAULT_REVOLVER, 2)
