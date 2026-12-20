extends Node2D

const Bullet = preload("res://combat/bullet.gd")
const Slime = preload("res://enemy/slime.tscn")
const Mint = preload("res://enemy/mint_slime.tscn")
const Machine = preload("res://enemy/gumball_machine.tscn")
const ENCOUNTERS := [
	[],
	[[Slime, Vector2(160, -240)], [Slime, Vector2(420, 220)]],
	[[Mint, Vector2(40, 180)], [Machine, Vector2(580, -180)]],
]
const HALF := Vector2(1160, 600)
const DOOR_HALF := 155.0

@onready var player: CharacterBody2D = $Player
@onready var black: ColorRect = $Overlay/Black
var room := 0
var cleared := [0]
var remaining := 0
var transitioning := false


func _ready() -> void:
	var walls := StaticBody2D.new()
	add_child(walls)
	for side in [-1, 1]:
		_wall(walls, Vector2(side * (HALF.x + 60), 0), Vector2(120, 1440))
		_wall(walls, Vector2(0, side * (HALF.y + 60)), Vector2(2320, 120))


func _wall(body: StaticBody2D, center: Vector2, size: Vector2) -> void:
	var collider := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = size
	collider.shape = rect
	collider.position = center
	body.add_child(collider)


func _physics_process(_delta: float) -> void:
	if transitioning or remaining > 0 or absf(player.position.y) > DOOR_HALF - 55:
		return
	var side := signi(roundi(player.position.x))
	if absf(player.position.x) < HALF.x - 90 or not _has_exit(side):
		return
	if Input.get_axis("move_left", "move_right") * side > 0:
		_travel(side)


func _has_exit(side: int) -> bool:
	return room + side >= 0 and room + side < ENCOUNTERS.size()


func _travel(side: int) -> void:
	transitioning = true
	get_tree().paused = true
	var fade := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	fade.tween_property(black, "color:a", 1.0, 0.18)
	fade.tween_callback(_enter.bind(side))
	fade.tween_interval(0.1)
	fade.tween_property(black, "color:a", 0.0, 0.22)
	await fade.finished
	get_tree().paused = false
	transitioning = false


func _exit_tree() -> void:
	if transitioning:
		get_tree().paused = false


func _enter(side: int) -> void:
	for child in get_children():
		if child is Bullet:
			child.queue_free()
	room += side
	player.position = Vector2(-side * (HALF.x - 240), 0)
	player.velocity = Vector2.ZERO
	player.reset_physics_interpolation()
	if room not in cleared:
		for spawn in ENCOUNTERS[room]:
			var enemy: Node2D = spawn[0].instantiate()
			enemy.position = spawn[1]
			add_child(enemy)
			remaining += 1
			enemy.tree_exited.connect(_enemy_gone, CONNECT_ONE_SHOT)
	queue_redraw()


func _enemy_gone() -> void:
	remaining -= 1
	if remaining == 0 and is_inside_tree():
		cleared.append(room)
		queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(-HALF - Vector2.ONE * 120, HALF * 2 + Vector2.ONE * 240), Color("452d32"))
	var tile: Color = [Color("e9cfa3"), Color("dcb291"), Color("b8cdc1")][room]
	for x in range(16):
		for y in range(8):
			var pos := Vector2(x * 145, y * 150) - HALF
			draw_rect(Rect2(pos, Vector2(143, 148)), tile if (x+y)%2 else tile.darkened(0.08))
	draw_rect(Rect2(-HALF, HALF * 2), Color("81493c"), false, 20)
	for side in [-1, 1]:
		if not _has_exit(side):
			continue
		var center := Vector2(side * (HALF.x + 35), 0)
		var door := Rect2(center - Vector2(76, DOOR_HALF), Vector2(152, DOOR_HALF * 2))
		draw_rect(door, Color("271e29"))
		draw_rect(door, Color("ffc56b"), false, 12)
		if remaining > 0:
			for y in range(-120, 121, 48):
				draw_rect(Rect2(center + Vector2(-68, y - 18), Vector2(136, 36)), Color("b74c39"))
		else:
			var tip := center + Vector2(side * 32, 0)
			for dy in [-50, 50]:
				draw_line(tip, tip + Vector2(-side * 52, dy), Color("ffe595"), 16)
