extends Control

const GAME_SCENE := "res://main_scene/rooms.tscn"

@onready var start_button: Button = $Center/Menu/StartButton


func _ready() -> void:
	start_button.grab_focus()


func _on_start_pressed() -> void:
	get_tree().change_scene_to_file(GAME_SCENE)


func _on_quit_pressed() -> void:
	get_tree().quit()
