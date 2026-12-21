extends Node2D

signal shot_fired(duration: float, body_attack_offset: float)

const BULLET_SCENE := preload("res://combat/bullet.tscn")
const BARREL_STEP := TAU / 3.0
const BOTTLES: Array[Texture2D] = [
	preload("res://asset/weapon/sauce_01_default.png"),
	preload("res://asset/weapon/sauce_02_default.png"),
	preload("res://asset/weapon/sauce_03_default.png"),
]
const BULLETS: Array[Texture2D] = [
	preload("res://asset/weapon/saucebullet_01.png"),
	preload("res://asset/weapon/saucebullet_02.png"),
	preload("res://asset/weapon/saucebullet_03.png"),
]

@export_group("Rotation")
@export_range(0.3, 6.0, 0.05) var max_turns_per_second := 2.6
@export_range(0.1, 3.0, 0.05) var spin_up_seconds := 0.65
@export_range(0.1, 3.0, 0.05) var spin_down_seconds := 0.8
@export_group("Appearance")
@export_range(10.0, 70.0, 1.0) var barrel_radius := 36.0
@export_range(0.0, 30.0, 1.0) var depth_offset := 13.0
@export_range(0.4, 1.2, 0.01) var bottle_scale := 0.82
@export var barrel_center := Vector2(0, -134)
@export_group("Projectile Effects")
@export var hit_effects: Array[WeaponHit]
## 每转一圈的平均射击次数。与旋转相位错开，使三个瓶嘴在不同位置出弹。
@export_range(1.0, 6.0, 0.05) var shots_per_turn := 3.4
## 每发子弹偏离瞄准方向的最大随机角度。
@export_range(0.0, 20.0, 0.5, "suffix:°") var spread_degrees := 4.0

var rotor_angle := -0.001
var turns_per_second := 0.0
var last_fired := -1
var recoil := 0.0
var firing_progress := 0.0
var next_barrel := 0


func _process(delta: float) -> void:
	var aim := get_global_mouse_position() - global_position
	if aim.length_squared() > 2.0:
		global_rotation = aim.angle() + PI / 2.0
	var firing := Input.is_action_pressed(&"shoot")
	var target_speed := max_turns_per_second if firing else 0.0
	var ramp_time := spin_up_seconds if firing else spin_down_seconds
	turns_per_second = move_toward(turns_per_second, target_speed, max_turns_per_second * delta / ramp_time)
	rotor_angle += turns_per_second * TAU * delta
	if firing:
		firing_progress += turns_per_second * shots_per_turn * delta
		while firing_progress >= 1.0:
			firing_progress -= 1.0
			_fire(next_barrel)
			next_barrel = posmod(next_barrel - 1, 3)
	else:
		firing_progress = 0.0
	rotor_angle = fposmod(rotor_angle, TAU)
	recoil = move_toward(recoil, 0.0, delta * 8.0)
	queue_redraw()


func _barrel_depth(index: int) -> float:
	return cos(rotor_angle + index * BARREL_STEP)


func _barrel_position(index: int) -> Vector2:
	var angle := rotor_angle + index * BARREL_STEP
	return barrel_center + Vector2(sin(angle) * barrel_radius, cos(angle) * depth_offset)


func _barrel_scale(index: int) -> float:
	return bottle_scale * lerpf(0.91, 1.05, (_barrel_depth(index) + 1.0) * 0.5)


func _draw() -> void:
	# Fixed grip and axle sit behind the rotating bottle cluster.
	var grip_end := barrel_center + Vector2(0, 90)
	draw_line(grip_end + Vector2(0, 24), barrel_center, Color("#3b3030"), 23.0, true)
	draw_line(grip_end + Vector2(0, 20), barrel_center, Color("#938078"), 13.0, true)
	draw_line(grip_end + Vector2(-35, 0), grip_end + Vector2(35, 0), Color("#3b3030"), 20.0, true)
	draw_line(grip_end + Vector2(-35, 0), grip_end + Vector2(35, 0), Color("#938078"), 12.0, true)

	# Draw back to front in a single CanvasItem; no coincident z layers.
	var order: Array[int] = [0, 1, 2]
	order.sort_custom(func(a: int, b: int) -> bool:
		var da := _barrel_depth(a)
		var db := _barrel_depth(b)
		return a < b if is_equal_approx(da, db) else da < db
	)
	for index in order:
		var center := _barrel_position(index)
		var scale_factor := _barrel_scale(index)
		if index == last_fired:
			center.y += recoil * 7.0
		var dimensions := BOTTLES[index].get_size() * scale_factor
		draw_texture_rect(BOTTLES[index], Rect2(center - dimensions / 2.0, dimensions), false)

	# The hands stay on the non-rotating grip.
	for side in [-1, 1]:
		var hand_center := grip_end + Vector2(side * 34, 3)
		draw_circle(hand_center, 12.0, Color("#b63e4e"), true, -1.0, true)
		draw_circle(hand_center + Vector2(0, -1), 8.0, Color("#fff2ec"), true, -1.0, true)


func _fire(index: int) -> void:
	if index >= hit_effects.size() or hit_effects[index] == null:
		return
	var bullet := BULLET_SCENE.instantiate()
	get_tree().current_scene.add_child(bullet)
	bullet.global_position = to_global(_barrel_position(index) + Vector2(0, -75 * _barrel_scale(index)))
	var spread := deg_to_rad(spread_degrees)
	var direction := (-global_transform.y.normalized()).rotated(randf_range(-spread, spread))
	bullet.launch(get_parent() as Node2D, direction, hit_effects[index], BULLETS[index])
	last_fired = index
	recoil = 1.0
	shot_fired.emit(1.0 / maxf(turns_per_second * shots_per_turn, 1.0), 0.0)
