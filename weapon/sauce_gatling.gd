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
@export var aura_color := Color("#a052ed")
@export_range(1.0, 12.0, 0.5, "suffix:px") var aura_width := 4.5
@export_range(0.0, 1.0, 0.05) var aura_adhesion := 0.7
@export_range(0.0, 5.0, 0.1, "suffix:px") var aura_flow := 2.3
@export_range(0.0, 3.0, 0.05) var aura_flow_speed := 1.0
@export_range(0.0, 20.0, 0.5, "suffix:px") var aura_stretch := 10.0
@export_range(0.0, 20.0, 0.5, "suffix:px") var idle_float_radius := 7.0
@export_range(0.0, 3.0, 0.05) var idle_float_speed := 1.0
@export_range(0.0, 25.0, 0.5, "suffix:px") var group_float_radius := 9.0
@export_range(0.0, 1.0, 0.05) var individual_float_ratio := 0.4
@export_group("念力手")
## X 相对可见瓶身中线，Y 相对旋转中心。
@export var hand_offset := Vector2(0, 102)
@export_range(30.0, 160.0, 1.0, "suffix:px") var hand_spacing := 64.0
## 水平瞄准时双手的中心间距，竖直瞄准时使用 Hand Spacing。
@export_range(20.0, 160.0, 1.0, "suffix:px") var horizontal_hand_spacing := 44.0
@export_range(5.0, 20.0, 0.5, "suffix:px") var hand_radius := 10.0
@export_group("Projectile Effects")
## 依次为红、黄、白三种子弹，展开对应资源的 Damage 调整伤害。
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
var aura := Polygon2D.new()
var aura_material := ShaderMaterial.new()
var float_clock := 0.0
var flow_clock := 0.0
var float_phases := PackedFloat32Array()
var trailing_centers := PackedVector2Array()
static var distance_maps: Array[Texture2D] = []
static var body_edges: Array[Vector2] = []
var hand_center := Vector2.ZERO
var hand_half_spacing := 0.0


# Two chamfer passes, cached once for all instances. Padding keeps the
# membrane continuous even when the source art touches a texture edge.
static func _distance_map(source: Texture2D) -> Texture2D:
	var art := source.get_image()
	if art.is_compressed():
		art.decompress()
	var w := art.get_width() + 128
	var h := art.get_height() + 128
	var pixels := PackedByteArray()
	pixels.resize(w * h)
	pixels.fill(252)
	var edges := Vector2(art.get_width(), 0)
	for y in art.get_height():
		for x in art.get_width():
			if art.get_pixel(x, y).a >= 0.5:
				pixels[(y + 64) * w + x + 64] = 0
				# Ignore the nozzle and the loose cap above the bottle body.
				if y >= art.get_height() * 0.5:
					edges.x = minf(edges.x, x)
					edges.y = maxf(edges.y, x + 1)
	body_edges.append(edges / art.get_width())
	for step: int in [1, -1]:
		var row := step * w
		for j in range(w + 1, pixels.size() - w - 1):
			var i := j if step == 1 else pixels.size() - 1 - j
			var straight := mini(pixels[i-step], pixels[i-row]) + 4
			var diagonal := mini(pixels[i-row-1], pixels[i-row+1]) + 6
			pixels[i] = mini(pixels[i], mini(straight, diagonal))
	var field := Image.create_from_data(w, h, false, Image.FORMAT_R8, pixels)
	# Smooth only the aura, keeping the original artwork crisp.
	field.resize(w / 2, h / 2, Image.INTERPOLATE_BILINEAR)
	field.resize(w, h, Image.INTERPOLATE_BILINEAR)
	return ImageTexture.create_from_image(field)


func _ready() -> void:
	aura.name = "PsychicAura"
	aura.show_behind_parent = true
	aura_material.shader = preload("res://weapon/gatling_aura.gdshader")
	var rng := RandomNumberGenerator.new()
	for i in 3:
		float_phases.append(rng.randf_range(0.0, TAU))
		trailing_centers.append(_barrel_position(i))
		if distance_maps.size() <= i:
			distance_maps.append(_distance_map(BOTTLES[i]))
		aura_material.set_shader_parameter("bottle%d" % i, distance_maps[i])
	aura.material = aura_material
	add_child(aura)
	_update_aura()


func _process(delta: float) -> void:
	float_clock += delta * idle_float_speed
	flow_clock += delta * aura_flow_speed
	var aim := get_global_mouse_position() - global_position
	if aim.length_squared() > 2.0:
		global_rotation = aim.angle() + PI / 2.0
	var firing := Input.is_action_pressed(&"shoot")
	var target_speed := max_turns_per_second if firing else 0.0
	var ramp_time := spin_up_seconds if firing else spin_down_seconds
	var rotating := turns_per_second > 0.0
	turns_per_second = move_toward(turns_per_second, target_speed, max_turns_per_second * delta / ramp_time)
	if rotating != (turns_per_second > 0.0):
		GameAudio.play_sound("加特林停转" if rotating else "加特林启动")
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
	_update_aura(delta)
	queue_redraw()


func _barrel_depth(index: int) -> float:
	return cos(rotor_angle + index * BARREL_STEP)


func _idle_weight() -> float:
	return 1.0 - smoothstep(0.0, max_turns_per_second * 0.55, turns_per_second)


func _floating_center() -> Vector2:
	var t := float_clock
	var drift := Vector2(0.48 * sin(t * 1.27), 0.78 * sin(t * 2.05) + 0.22 * sin(t * 0.86))
	return barrel_center + drift.limit_length() * group_float_radius * _idle_weight()


func _barrel_position(index: int) -> Vector2:
	var angle := rotor_angle + index * BARREL_STEP
	var center := _floating_center() + Vector2(sin(angle) * barrel_radius, cos(angle) * depth_offset)
	var t := float_clock * (1.0 + 0.09 * index) + float_phases[index]
	var drift := Vector2(0.58 * sin(t * 1.43) + 0.22 * cos(t * 2.37),
		0.78 * cos(t * 1.85) + 0.22 * sin(t * 0.89))
	return center + drift.limit_length() * idle_float_radius * individual_float_ratio * _idle_weight()


func _barrel_scale(index: int) -> float:
	return bottle_scale * lerpf(0.91, 1.05, (_barrel_depth(index) + 1.0) * 0.5)


func _bottle_rect(index: int) -> Rect2:
	var center := _barrel_position(index)
	if index == last_fired:
		center.y += recoil * 7.0
	var dimensions := BOTTLES[index].get_size() * _barrel_scale(index)
	return Rect2(center - dimensions / 2.0, dimensions)


func _update_aura(delta := 0.0) -> void:
	var bounds := Rect2(barrel_center, Vector2.ZERO)
	var left := INF
	var right := -INF
	for i in 3:
		var rect := _bottle_rect(i)
		left = minf(left, rect.position.x + rect.size.x * body_edges[i].x)
		right = maxf(right, rect.position.x + rect.size.x * body_edges[i].y)
		var center := rect.get_center()
		trailing_centers[i] = trailing_centers[i].lerp(center, 1.0 - exp(-delta / 0.045))
		var lag := (trailing_centers[i] - center) * (aura_stretch / 18.0)
		aura_material.set_shader_parameter("lag%d" % i, lag.limit_length(aura_stretch))
		bounds = bounds.merge(rect)
		aura_material.set_shader_parameter("rect%d" % i, Vector4(rect.position.x, rect.position.y, rect.size.x, rect.size.y))
	hand_center = Vector2((left + right) * 0.5, _floating_center().y) + hand_offset
	var horizontal := sin(global_rotation)
	hand_half_spacing = 0.5 * lerpf(hand_spacing, horizontal_hand_spacing, horizontal * horizontal)
	var reach := Vector2(hand_half_spacing + hand_radius, hand_radius)
	bounds = bounds.merge(Rect2(hand_center - reach, reach * 2.0))
	aura_material.set_shader_parameter("hands", Vector4(hand_center.x, hand_center.y, hand_half_spacing, hand_radius))
	aura_material.set_shader_parameter("tint", aura_color)
	aura_material.set_shader_parameter("width_px", aura_width)
	aura_material.set_shader_parameter("adhesion", aura_adhesion)
	aura_material.set_shader_parameter("flow", aura_flow)
	aura_material.set_shader_parameter("clock", flow_clock)
	bounds = bounds.grow(aura_width + aura_stretch + aura_flow + 22.0)
	aura.polygon = PackedVector2Array([bounds.position, Vector2(bounds.end.x, bounds.position.y),
		bounds.end, Vector2(bounds.position.x, bounds.end.y)])


func _draw() -> void:
	for side in [-1, 1]:
		var hand := hand_center + Vector2(side * hand_half_spacing, 0)
		draw_circle(hand, hand_radius, Color("#b63e4e"), true, -1.0, true)
		draw_circle(hand + Vector2(0, -0.8), hand_radius * 0.72, Color("#fff2ec"), true, -1.0, true)

	# Draw back to front in a single CanvasItem; no coincident z layers.
	var order: Array[int] = [0, 1, 2]
	order.sort_custom(func(a: int, b: int) -> bool:
		var da := _barrel_depth(a)
		var db := _barrel_depth(b)
		return a < b if is_equal_approx(da, db) else da < db
	)
	for index in order:
		draw_texture_rect(BOTTLES[index], _bottle_rect(index), false)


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
