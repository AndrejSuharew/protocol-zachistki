extends Node3D

enum DoorType { METAL, WOODEN }

@export_group("Door Settings")
@export var door_type: DoorType = DoorType.METAL
@export var is_locked: bool = false
@export var open_angle_deg: float = 90.0
@export var custom_color: Color = Color.WHITE # Если задан не белый — красим дверь в этот цвет при старте

@export_group("Node References")
@export var hinge: Node3D
@export var door_body: StaticBody3D
@export var interact_zone: Area3D

var max_health: int = 90
var current_health: int = 90
var is_open: bool = false
var is_destroyed: bool = false

func _ready() -> void:
	current_health = max_health
	# Настраиваем слои физики в зависимости от материала двери
	if door_type == DoorType.WOODEN:
		door_body.collision_layer = 2 # World_Obstacles (пули пролетают сквозь)
	else:
		door_body.collision_layer = 1 # World_Walls (непробиваемая стена)
	
	# Подключаем автоматическое открытие дверей врагами при подходе
	interact_zone.body_entered.connect(_on_body_entered)
	var mesh_inst := get_node_or_null("Hinge/DoorBody/MeshInstance3D") as MeshInstance3D
	if mesh_inst:
		var mat := StandardMaterial3D.new()
		if door_type == DoorType.METAL:
			if ResourceLoader.exists("res://assets/textures/steel.jpg"):
				mat.albedo_texture = load("res://assets/textures/steel.jpg")
			mat.metallic = 0.55
			mat.roughness = 0.45
			mat.albedo_color = custom_color if custom_color != Color.WHITE else Color(0.55, 0.6, 0.65)
		else:
			if ResourceLoader.exists("res://assets/textures/wood.jpg"):
				mat.albedo_texture = load("res://assets/textures/wood.jpg")
			mat.metallic = 0.0
			mat.roughness = 0.75
			mat.albedo_color = custom_color if custom_color != Color.WHITE else Color(0.75, 0.65, 0.55)

		mat.uv1_triplanar = true
		mat.uv1_scale = Vector3(0.8, 0.8, 0.8)
		mesh_inst.material_override = mat

func _process(delta: float) -> void:
	if is_destroyed:
		return
	var target_rot := deg_to_rad(open_angle_deg) if is_open else 0.0
	hinge.rotation.y = lerp_angle(hinge.rotation.y, target_rot, 8.0 * delta)

# Вызывается игроком по нажатию E (через дочерний скрипт InteractZone)
func toggle_door() -> void:
	if is_destroyed:
		return
	if is_locked:
		print("Дверь заперта и не поддается!")
		return
	is_open = not is_open

# Враги автоматически открывают незапертые двери на своем пути
func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("enemies") and not is_open and not is_locked and not is_destroyed:
		is_open = true

# Получение урона (работает только для деревянных дверей)
func take_damage(amount: int) -> void:
	if door_type == DoorType.METAL or is_destroyed:
		return
	
	current_health -= amount
	print("Деревянная дверь повреждена! Осталось ХП: ", current_health)
	if current_health <= 0:
		destroy_door()

func destroy_door() -> void:
	is_destroyed = true
	hinge.visible = false
	door_body.process_mode = Node.PROCESS_MODE_DISABLED
	print("Деревянная дверь разлетелась в щепки!")
