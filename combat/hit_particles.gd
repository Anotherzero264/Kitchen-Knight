extends Node2D

var tint := Color.WHITE
var style := 0
var age := 0.0
var duration := 0.32
var particles: Array[Vector4] = []
var direction := Vector2.RIGHT

static func spawn(at: Node2D, point: Vector2, color: Color, kind: int, aim: Vector2) -> void:
	if not is_instance_valid(at) or not at.is_inside_tree():
		return
	var fx := new()
	fx.tint = color
	fx.style = kind
	fx.direction = aim.normalized()
	var scene := at.get_tree().current_scene
	if scene == null:
		scene = at.get_tree().root
	scene.add_child(fx)
	fx.global_position = point


func _ready() -> void:
	z_index = 35
	duration = 0.4 if style == 2 else 0.3
	var count := 9 if style == 0 else 4 if style == 3 else 6
	for i in count:
		var angle := TAU * i / count + randf_range(-0.30, 0.30)
		particles.append(Vector4(angle, randf_range(55.0, 150.0), randf_range(3.5, 8.0), randf()))


func _process(delta: float) -> void:
	age += delta
	if age >= duration:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var t := clampf(age / duration, 0.0, 1.0)
	var fade := 1.0 - smoothstep(0.48, 1.0, t)
	for p in particles:
		var axis := Vector2.from_angle(p.x)
		var center := axis * p.y * (1.0 - pow(1.0-t, 2.0)) * 0.65 + direction * 18.0 * t
		var color := Color(tint, fade)
		if style == 0:
			var size := p.z * (1.0 - t * 0.5)
			var points := PackedVector2Array()
			for j in 14:
				var a := TAU * j / 14.0
				points.append(center + Vector2(cos(a)*size*1.65, sin(a)*size*0.68).rotated(p.x))
			draw_colored_polygon(points, color)
			draw_circle(center - axis * size * 0.4, size * 0.24, Color(tint.lightened(0.62), fade), true, -1, true)
		elif style == 3:
			draw_circle(center * 0.45 - Vector2(0, t * 15.0), p.z * 0.45, color, true, -1, true)
		else:
			var length := p.z * (2.4 if style == 2 else 1.5) * (1.0-t*0.4)
			var normal := axis.orthogonal()
			draw_colored_polygon(PackedVector2Array([center + axis*length, center + normal*p.z*0.45, center-axis*length*0.6, center-normal*p.z*0.45]), color)
	if style == 0:
		draw_arc(Vector2.ZERO, 8.0 + 25.0*t, 0.2, TAU-0.2, 26, Color(tint, fade*(1.0-t)*0.65), 3.0, true)
