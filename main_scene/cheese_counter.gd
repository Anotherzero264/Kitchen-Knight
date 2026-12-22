@tool
extends Control

@export_range(20, 200, 1) var icon_size := 70.0:
	set(value):
		icon_size = value
		_update_layout()
@export var count_font: Font:
	set(value):
		count_font = value
		_update_layout()
@export_range(12, 120, 1) var count_font_size := 42:
	set(value):
		count_font_size = value
		_update_layout()
@onready var count_label: Label = $Count

func _ready() -> void:
	_update_layout()

func _update_layout() -> void:
	var icon := get_node_or_null("Icon") as Sprite2D
	var label := get_node_or_null("Count") as Label
	if icon == null or label == null:
		return
	var texture_size := icon.texture.get_size()
	icon.scale = Vector2.ONE * icon_size / maxf(texture_size.x, texture_size.y)
	icon.position = Vector2.ONE * icon_size * 0.5
	label.position = Vector2(icon_size + 10.0, 0.0)
	label.size = Vector2(120.0, icon_size)
	label.add_theme_font_size_override("font_size", count_font_size)
	if count_font:
		label.add_theme_font_override("font", count_font)
	else:
		label.remove_theme_font_override("font")

func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		return
	var game := get_node_or_null("../..")
	if game != null:
		count_label.text = str(game.get("coins"))
