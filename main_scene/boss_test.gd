extends "res://main_scene/rooms.gd"

@export_group("Boss Test")
@export var player_start := Vector2(-900, 0)
@export_enum("菜刀", "番茄酱", "芥末酱", "蛋黄酱", "胡椒粉", "烤面包机", "酱料加特林", "加热菜刀") var starting_weapon := 0
@export var start_invincible := false


func _start_run() -> void:
	room = last_room()
	_enter(Vector2i.ZERO, player_start)
	player.invincible = start_invincible
	for id in catalog.size():
		player.obtain(id)
	player.equip(starting_weapon)
