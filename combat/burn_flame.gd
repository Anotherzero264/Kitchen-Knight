extends Node2D

var enemy: Node2D
var clock := 0.0

func _ready() -> void:
	z_index = 38
	top_level = true

func _process(delta: float) -> void:
	if not is_instance_valid(enemy) or enemy.health <= 0 or enemy.weapon_status.burn_remaining <= 0.0:
		queue_free()
		return
	clock += delta
	var art: Node2D = enemy.sprite
	var texture: Texture2D
	if art is AnimatedSprite2D:
		texture = art.sprite_frames.get_frame_texture(art.animation, art.frame)
	elif art is Sprite2D:
		texture = art.texture
	var height := 90.0
	if texture:
		height = texture.get_height() * absf(art.global_scale.y) * 0.5
	global_position = art.global_position - Vector2(0, height + 35.0 + sin(clock * 4.0) * 7.0)
	queue_redraw()

func _draw() -> void:
	var tilt := sin(clock * 8.0) * 2.4
	var points := PackedVector2Array([Vector2(-15,12), Vector2(-20,1), Vector2(-16,-9), Vector2(-7,-14), Vector2(-4+tilt,-27), Vector2(4,-17), Vector2(5,-9), Vector2(13,-12), Vector2(17,-4), Vector2(19,9), Vector2(13,18), Vector2(0,21), Vector2(-12,17), Vector2(-15,12)])
	draw_colored_polygon(points, Color("#ffb22130"))
	draw_polyline(points, Color("#ffcb22"), 4.0, true)
	var inner := PackedVector2Array([Vector2(0,11),Vector2(-6,5),Vector2(-4,-2),Vector2(2,-6),Vector2(1,2),Vector2(8,6),Vector2(5,12)])
	draw_polyline(inner, Color("#ffe56a"), 3.0, true)
	for i in 2:
		var t := fposmod(clock*0.8+i*0.5,1.0)
		draw_circle(Vector2(sin(clock*4+i*2)*10,-28-t*22),2.7*(1.0-t),Color(1,0.76,0.12,1.0-t),true,-1,true)
