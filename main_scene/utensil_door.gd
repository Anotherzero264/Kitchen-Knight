extends Node2D

const CROSS = preload("res://asset/background/knife_fork_closedpath.png")
const KNIFE = preload("res://asset/background/knife_closedpath.png")
const FORK = preload("res://asset/background/fork_closedpath.png")
@export_range(0.1, 2.0, 0.05) var duration := 0.55
@export_range(0.0, 600.0, 5.0) var flight_distance := 260.0
@export_range(0.0, 300.0, 5.0) var lift := 110.0
var openness := 0.0
var target_open := false
var flight_direction := Vector2.RIGHT
var cross := Sprite2D.new()
var knife := Sprite2D.new()
var fork := Sprite2D.new()

func _ready() -> void:
	cross.texture = CROSS
	knife.texture = KNIFE
	fork.texture = FORK
	for sprite in [cross, knife, fork]:
		add_child(sprite)
	_update_visual()

func set_open(value: bool) -> void:
	target_open = value

func _process(delta: float) -> void:
	openness = move_toward(openness, 1.0 if target_open else 0.0, delta / duration)
	_update_visual()

func _update_visual() -> void:
	var t := smoothstep(0.0, 1.0, openness)
	cross.visible = openness < 0.035
	for sprite in [knife, fork]:
		sprite.visible = not cross.visible and openness < 0.999
	var rise := sin(minf(t * 2.0, 1.0) * PI * 0.5) * lift
	var travel := smoothstep(0.15, 1.0, t) * flight_distance
	knife.position = flight_direction * travel + Vector2(0, -rise)
	fork.position = -flight_direction * travel + Vector2(0, -rise)
	knife.rotation = t * 0.65
	fork.rotation = -t * 0.65
	knife.modulate.a = 1.0 - smoothstep(0.30, 1.0, t)
	fork.modulate.a = knife.modulate.a
