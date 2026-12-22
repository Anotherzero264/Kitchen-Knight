@tool
extends Control

@export_range(20, 120) var heart_size := 50:
	set(value):
		heart_size = value
		queue_redraw()
@export_range(-10, 50) var spacing := 0:
	set(value):
		spacing = value
		queue_redraw()
@export var boss_bar := false
@export_range(1, 30) var boss_heart_count := 15
## 只影响编辑器预览，-1 表示满血。
@export_range(-1, 1000) var preview_health := -1:
	set(value):
		preview_health = value
		queue_redraw()

const HEARTS := [
	preload("res://asset/frame/heart_02.png"),
	preload("res://asset/frame/heart_03.png"),
	preload("res://asset/frame/heart_01.png"),
]
var regions: Array[Rect2] = []
var maximum := -1
var current := -1


func _ready() -> void:
	regions.clear()
	for texture in HEARTS:
		var image: Image = texture.get_image()
		if image.is_compressed():
			image.decompress()
		regions.append(Rect2(image.get_used_rect()))
	_sync()


func _process(_delta: float) -> void:
	_sync()


func _sync() -> void:
	if boss_bar:
		var boss := get_tree().get_first_node_in_group("fish_boss")
		visible = Engine.is_editor_hint() or is_instance_valid(boss)
		if not visible:
			return
		var limit := boss_heart_count * 2
		var hp := limit if Engine.is_editor_hint() else ceili(clampf(boss.health / float(boss.max_health), 0.0, 1.0) * limit)
		if maximum != limit or current != hp:
			maximum = limit
			current = hp
			queue_redraw()
		var row_width := boss_heart_count * heart_size + (boss_heart_count - 1) * spacing
		offset_left = -row_width / 2.0
		offset_right = row_width / 2.0
		return
	var player := get_node_or_null("../../Player")
	if not player or player.get("max_health") == null:
		return
	var limit: int = player.max_health
	var hp: int = preview_health if Engine.is_editor_hint() else player.health
	if Engine.is_editor_hint() and hp < 0:
		hp = limit
	if maximum != limit or current != hp:
		maximum = limit
		current = hp
		queue_redraw()
	var count := ceili(maximum / 2.0)
	var bounds := Vector2(count * heart_size + maxi(count - 1, 0) * spacing, heart_size)
	if size != bounds:
		size = bounds


func heart_state(index: int) -> int:
	return clampi(current - index * 2, 0, 2)


func _draw() -> void:
	if regions.size() != HEARTS.size():
		return
	for i in ceili(maximum / 2.0):
		var state := heart_state(i)
		var source := regions[state]
		var extent := source.size * heart_size / maxf(source.size.x, source.size.y)
		var center := Vector2.ONE * heart_size * 0.5 + Vector2.RIGHT * i * (heart_size + spacing)
		draw_texture_rect_region(HEARTS[state], Rect2(center - extent * 0.5, extent), source)
