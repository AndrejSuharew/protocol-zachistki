extends Area3D
func interact(_player: CharacterBody3D) -> void:
	owner.toggle_door()
