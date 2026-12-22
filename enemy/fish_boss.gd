extends "res://enemy/slime.gd"

enum Phase { CHASE, AIM, DASH, DRIFT, RECOAT, RECOAT_LOWER }
enum Appearance { NORMAL, SAUCE }

@export_group("酱汁状态")
@export var sauce_frames: SpriteFrames = preload("res://enemy/fish_sauce_frames.tres")
@export_range(0, 500, 1) var max_shield := 30.0
@export_range(0.1, 5.0, 0.05, "suffix:s") var recoat_flop_seconds := 0.65
@export_range(0.1, 2.0, 0.01, "suffix:s") var recoat_flip_seconds := 0.45
@export_range(0.5, 10.0, 0.05, "suffix:s") var recoat_duration := 2.5
@export_range(0.1, 10.0, 0.1, "suffix:s") var recoat_walk_seconds := 2.0
@export_range(0, 300, 5, "suffix:px") var recoat_hop_distance := 95.0
@export_range(0, 200, 5, "suffix:px") var recoat_hop_height := 85.0
## 横轴是恢复时间比例，纵轴是醋覆盖比例。
@export var sauce_recovery_curve: Curve
@export_group("醋轨迹")
## 原地恢复时，每拍地一次，酱汁椭圆的两个半径各增加的距离。
@export_range(0.0, 60.0, 1.0, "suffix:px") var recoat_sauce_growth := 14.0
@export_range(0.0, 1.0, 0.05) var recoat_sauce_variation := 0.95
var recoat_pool: Dictionary = {}
var recoat_pool_radius := Vector2.ZERO
## 玩家脚下有醋时降低的移动速度百分比，离开后立即解除。
@export_range(0.0, 100.0, 1.0, "suffix:%") var sauce_trail_slow_percent := 20.0
@export_range(0.2, 10.0, 0.1, "suffix:s") var sauce_trail_lifetime := 4.0
@export_range(0.1, 4.0, 0.1, "suffix:s") var sauce_trail_fade := 1.1
@export_range(0.3, 1.0, 0.05) var sauce_trail_shadow_ratio := 0.8
@export var sauce_trail_color := Color("702811")
@export var sauce_trail_rim := Color("88341c")
@export var sauce_trail_glint := Color("efae95")
@export_range(0.0, 1.0, 0.05) var sauce_trail_gloss := 0.85
@export_range(0.0, 1.0, 0.01) var sauce_trail_opacity := 0.65
@export_range(0.0, 0.7, 0.01) var sauce_trail_groove_width := 0.35
@export_range(0.0, 1.0, 0.05) var sauce_trail_groove_strength := 0.9
const SAUCE_TRAIL = preload("res://enemy/fish_sauce_trail.gd")
var sauce_trail: Node2D
var trail_previous := Vector2.INF
var trail_distance := 0.0
@export_group("酱汁状态")
@export_range(1, 5, 1) var recoat_flop_rounds := 3
@export_range(1, 5, 1) var recoat_dash_count := 2
var recovery_dash := false
var recoat_pending := false
var recoat_left := 0.0
var recoat_total := 0.0
var recoat_time_scale := 1.0
var recoat_round := 0
var recoat_flipped := false
@export_range(0.05, 4.0, 0.05, "suffix:s") var sauce_fade_seconds := 1.2
@export_range(0, 32) var shell_piece_count := 10
@export_range(0, 1000, 10, "suffix:px/s") var shell_piece_speed := 410.0
@export_range(0.1, 1.5, 0.05, "suffix:s") var shell_piece_lifetime := 0.55
var sauce_amount := 0.0
var sauce_tween: Tween
@onready var shield: float = max_shield
var normal_frames: SpriteFrames
var appearance := Appearance.NORMAL

@onready var fish: AnimatedSprite2D = $FootPivot/Fish
@onready var squash_pivot: Marker2D = $FootPivot/SquashPivot
var squash_center := Vector2.ZERO
var squash_gradient := 0.0

@export_group("摇摆走路")
@export_range(0.25, 2.0, 0.01, "suffix:s") var walk_cycle := 0.78
## 相对尾部的最大转角。超过 90° 时鱼嘴会朝下。
@export_range(0, 120, 1, "degrees") var walk_bend_degrees := 112.0
## 从尾端到开始弯曲的位置，占站立高度的比例。
@export_range(0, 0.55, 0.01) var straight_tail_ratio := 0.36
## 从贴图顶部往下，鱼嘴和眼睛一起摆动。设为 0 恢复原始弯曲。
@export_range(0, 160, 1, "suffix:px") var head_sway_guard := 96.0
## 从 SquashPivot 向上、向下各保护多少像素。范围内只摆动，范围外渐进挤压。
@export_range(0, 660, 1, "suffix:px") var squash_free_radius := 220.0
## 与左右摆动共用曲线，每半个周期换一次支撑侧。
@export_range(0, 15, 0.5, "degrees") var walk_tilt := 6.0
@export_range(0, 0.3, 0.01) var head_delay := 0.14
@export_range(0, 0.2, 0.005) var walk_squash := 0.065
@export var sway_curve: Curve
@export var step_curve: Curve
var walk_phase := 0.0
var walk_weight := 0.0
var arc_base_y := 0.0
var arc_radius := 0.0
var upright_height := 1.0
var arc_length := 0.0
var head_angle := 0.0

@export_group("贴图碰撞")
## 按原图像素向内收缩，鱼身与接触伤害共用该轮廓。
@export_range(0, 32, 1, "suffix:px") var collision_inset := 10.0
## 仅站立帧生效。从可见鱼头顶部往下量，设为 0 恢复完整内缩轮廓。
@export_range(0, 500, 1, "suffix:px") var upright_head_cut := 120.0
var last_head_cut := -1.0
var collision_frames := {}
var last_inset := -1.0

@export_group("连续冲刺")
@export_range(1, 10) var dash_count := 3
## 首冲抛出的初速度。后续冲刺按此速度的一定比例拍地发力。
@export_range(100, 4000, 10, "suffix:px/s") var dash_speed := 1300.0
## 开始刹车前的行驶距离。之后还会按当前速度滑行。
@export_range(100, 5000, 10, "suffix:px") var dash_distance := 1500.0
@export_range(0, 450, 5, "suffix:px") var hop_distance := 145.0
@export_range(0, 300, 5, "suffix:px") var hop_height := 115.0
@export_range(0.1, 20, 0.1, "suffix:s") var chase_min := 3.5
@export_range(0.1, 20, 0.1, "suffix:s") var chase_max := 5.5
@export_range(0.0, 3.0, 0.05, "suffix:s") var windup_seconds := 0.65
@export_range(1.0, 30.0, 0.5) var turn_speed := 9.0
@export_range(200, 10000, 50, "suffix:px/s²") var chase_acceleration := 2150.0
@export_group("冲刺漂移")
## 冲刺和滑行时，武器击退速度乘以此倍率再除以鱼的重量。
@export_range(0, 20, 0.5) var drift_knockback_multiplier := 6.0
## 限制冲刺和滑行时连续命中叠加的速度，已超过上限时仍允许反向减速。
@export_range(100, 4000, 10, "suffix:px/s") var drift_knockback_speed_limit := 1000.0
## 滑行每走过该距离最多转动一弧度，停车时无法转向。
@export_range(60, 800, 5, "suffix:px") var turning_radius := 210.0
## 过弯时低于此速度的 55% 才会再次扑腾，不会自动补到该速度。
@export_range(50, 900, 10, "suffix:px/s") var corner_speed := 390.0
## 滑行扑腾和翻身拍地时叠加的速度。
@export_range(50, 1200, 10, "suffix:px/s") var turn_impulse := 460.0
## 后续冲刺第二、三下拍地的补力基数。
@export_range(0, 1000, 10, "suffix:px/s") var flop_impulse := 210.0
@export_range(10, 2000, 10, "suffix:px/s²") var slide_friction := 460.0
@export_range(0, 1, 0.01) var relaunch_ratio := 0.74
## 三次拍地在扑腾动画中的时间比例，对应高度曲线的三次离地。
@export var slap_times := Vector3(0.06, 0.44, 0.75)
var next_slap := 0
var flip_slap_pending := false
## 速度越快，刹车后滑行的距离越长。数值越小，滑行越远。
@export_range(200, 10000, 50, "suffix:px/s²") var brake_force := 1600.0
@export_range(0, 300, 5, "suffix:px") var wall_brake_margin := 90.0
## 侧向加速度上限。越低越容易甩尾，越高越贴近鱼头方向。
@export_range(100, 10000, 50, "suffix:px/s²") var lateral_grip := 250.0
## 减速入弯后逐渐恢复抓地力，控制尾部跟随鱼头的速度。
@export_range(100, 4000, 50, "suffix:px/s²") var corner_grip := 950.0
## 转向弹簧的响应频率和阻尼。降低阻尼能增加回摆。
@export_range(1, 20, 0.1) var steering_response := 3.6
@export_range(0.4, 1.2, 0.01) var steering_damping := 0.52
@export_range(30, 1440, 5, "suffix:°/s") var drift_turn_speed := 115.0
## 转向起步与反打时的角加速度上限。速度越高，转向越吃力。
@export_range(30, 1800, 10, "suffix:°/s²") var drift_turn_acceleration := 260.0
## 撞墙时保留少量回弹，防止正面撞墙后原地转身。
@export_range(0, 0.5, 0.01) var wall_restitution := 0.2
## 鱼头对准且速度低于该比例，才开始下一段扑腾。
@export_range(0.1, 0.9, 0.01) var exit_speed_ratio := 0.42
@export_range(1, 30, 0.5, "suffix:°") var aim_tolerance := 8.0
## 转弯拖得太久时逐步放宽角度，并允许鱼头扫过目标时直接起冲。
@export_range(1, 60, 1, "suffix:°") var relaxed_aim_tolerance := 24.0
## 到时锁定当前目标方向，不再追着移动的玩家一直绕圈。
@export_range(1, 8, 0.1, "suffix:s") var aim_lock_seconds := 3.2
@export_group("姿势过渡")
## 最后一冲直线滑行到该速度后，才开始起身。
@export_range(0, 600, 10, "suffix:px/s") var rise_speed := 160.0
@export_range(0, 60, 1, "degrees") var max_dash_tilt := 30.0
@export var upright_shadow_offset := Vector2(0, 93)
@export var upright_shadow_scale := Vector2(2.1, 0.72)
@export var dash_shadow_offset := Vector2(0, 93)
@export var dash_shadow_scale := Vector2(5.52, 1.47)

@export_group("扑腾动画")
@export_range(0, 2, 0.01, "suffix:s") var drift_flop_seconds := 0.65
@export_range(0, 2, 0.01, "suffix:s") var dash_flop_seconds := 0.36
@export_range(0, 120, 1, "suffix:px") var flop_height := 32.0
@export_range(0, 30, 1, "degrees") var flop_pitch := 9.0
@export var flop_height_curve: Curve
@export var flop_pitch_curve: Curve
@export_range(0, 75, 1, "degrees") var flop_bend := 62.0
@export var flop_bend_curve: Curve

@export_group("滑行拍地翻身")
@export_range(0, 2, 0.01, "suffix:s") var flip_seconds := 0.76
@export_range(0.1, 0.9, 0.01) var flip_air_ratio := 0.71
@export_range(0, 75, 1, "degrees") var flip_bend := 74.0
@export_range(0, 200, 1, "suffix:px") var flip_height := 84.0
var spin := 0.0
var roll := 1.0
@export var flip_bend_curve: Curve

var flip_time := -1.0
var flip_to_left := false
var bend_angle := 0.0
var bend_center: Vector2
var half_length: float

var flop_elapsed := 0.0
var flop_duration := 0.0
var flop_lift := 0.0
var phase := Phase.CHASE
var time_left := 0.0
var dashes_left := 0
var dash_travelled := 0.0
var hop_step := Vector2.ZERO
var hop_vector := Vector2.ZERO
var hop_progress := 0.0
var lift := 0.0
var heading := Vector2.RIGHT
var wall_normal := Vector2.ZERO
var last_dash := Vector2.RIGHT
var rise_left := 0.0
var rise_duration := 0.0
var pose_index := 0
var shadow_offset := Vector2.ZERO
var lower_seconds := 0.0
var rise_seconds := 0.0
var outlines := {}
var drive_velocity := Vector2.ZERO
var yaw_speed := 0.0
var turn_elapsed := 0.0
var slap_turn_left := 0.0
var locked_aim := Vector2.ZERO


func _duration(clip: StringName) -> float:
	var frames := fish.sprite_frames
	var units := 0.0
	for i in frames.get_frame_count(clip):
		units += frames.get_frame_duration(clip, i)
	return units / maxf(0.001, frames.get_animation_speed(clip) * fish.speed_scale)


func _ready() -> void:
	sound_prefix = "鱼"
	GameAudio.play_sound("鱼出场")
	add_to_group("fish_boss")
	normal_frames = fish.sprite_frames
	if shield > 0.0 and sauce_frames:
		fish.sprite_frames = sauce_frames
		appearance = Appearance.SAUCE
		sauce_amount = 1.0
	_update_bend_geometry()
	walk_wobble.shadow.offset = Vector2.ZERO
	fish.frame_changed.connect(_align_feet)
	lower_seconds = _duration(&"prepare")
	rise_seconds = _duration(&"recover")
	fish.play(&"idle")
	_begin_chase()
	if is_instance_valid(player):
		heading = _aim()
	_update_facing()


func _update_bend_geometry() -> void:
	var idle := fish.sprite_frames.get_frame_texture(&"idle", 0) as AtlasTexture
	var r := idle.region
	upright_height = r.size.y
	fish.material.set_shader_parameter(&"upright_px", Vector4(r.position.x, r.position.y, r.size.x, r.size.y))
	var dash := fish.sprite_frames.get_frame_texture(&"dash", 0) as AtlasTexture
	var region := dash.region
	bend_center = dash.margin.position + region.size * 0.5 - dash.get_size() * 0.5
	half_length = region.size.x * 0.5
	fish.material.set_shader_parameter(&"frame_px", Vector4(region.position.x, region.position.y, region.size.x, region.size.y))


func _update_sauce_phase() -> void:
	var recoating := phase == Phase.RECOAT
	var target := Appearance.SAUCE if (shield > 0.0 or recoating) and sauce_frames else Appearance.NORMAL
	if appearance == target:
		return
	appearance = target
	if sauce_tween:
		sauce_tween.kill()
	if target == Appearance.NORMAL:
		_break_shell()
	else:
		fish.material.set_shader_parameter(&"break_flash", 0.0)
		_swap_frames(sauce_frames)
	var goal := 1.0 if target == Appearance.SAUCE else 0.0
	sauce_tween = create_tween()
	var duration := recoat_total if recoating else sauce_fade_seconds
	if target == Appearance.SAUCE:
		var start := sauce_amount
		sauce_tween.tween_method(func(t: float):
			var progress := sauce_recovery_curve.sample(t) if sauce_recovery_curve else t * t
			_set_sauce_amount(lerpf(start, goal, clampf(progress, 0.0, 1.0)))
		, 0.0, 1.0, duration)
		sauce_tween.tween_callback(_set_sauce_amount.bind(goal))
	else:
		sauce_tween.tween_method(_set_sauce_amount, sauce_amount, goal, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if target == Appearance.NORMAL:
		sauce_tween.tween_callback(_swap_frames.bind(normal_frames))


func _set_sauce_amount(value: float) -> void:
	sauce_amount = value
	fish.material.set_shader_parameter(&"clean_mix", 1.0 - value)


func _swap_frames(frames: SpriteFrames) -> void:
	if fish.sprite_frames == frames:
		return
	var clip := fish.animation
	var frame := fish.frame
	var progress := fish.frame_progress
	var speed := fish.get_playing_speed()
	fish.frame_changed.disconnect(_align_feet)
	fish.sprite_frames = frames
	fish.material.set_shader_parameter(&"clean_mix", 0.0 if frames == normal_frames else 1.0 - sauce_amount)
	_update_bend_geometry()
	fish.play(clip, speed / fish.speed_scale if fish.speed_scale != 0.0 else 1.0)
	fish.set_frame_and_progress(frame, progress)
	fish.frame_changed.connect(_align_feet)
	_align_feet()


func _break_shell() -> void:
	GameAudio.play_sound("鱼破盾")
	fish.material.set_shader_parameter(&"break_flash", 0.62)
	create_tween().tween_property(fish.material, "shader_parameter/break_flash", 0.0, 0.11)
	var body := $CollisionPolygon2D as CollisionPolygon2D
	var points := body.polygon
	if points.is_empty():
		return
	var center := Vector2.ZERO
	for point in points:
		center += point
	center /= points.size()
	for i in shell_piece_count:
		var p := points[i * points.size() / shell_piece_count]
		var shard := Polygon2D.new()
		shard.polygon = PackedVector2Array([Vector2(-12,-6),Vector2(3,-10),Vector2(13,-3),Vector2(5,10),Vector2(-8,6)])
		shard.vertex_colors = PackedColorArray([Color("ffb75a"), Color("ffd28c"), Color("bd5728"), Color("772918"), Color("a53b1d")])
		shard.scale = Vector2.ONE * randf_range(0.6, 1.35)
		shard.z_index = 4
		add_child(shard)
		shard.top_level = true
		var start := body.to_global(center.lerp(p, 0.8))
		var direction := body.to_global(center).direction_to(body.to_global(p))
		var impulse := (direction + Vector2.UP * 0.65) * shell_piece_speed * randf_range(0.7, 1.2)
		var duration := shell_piece_lifetime * randf_range(0.8, 1.15)
		var spin_rate := randf_range(-12.0, 12.0)
		shard.global_position = start
		var flight := shard.create_tween()
		flight.tween_method(func(t: float):
			shard.global_position = start + impulse * t + Vector2.DOWN * 720.0 * t * t
			shard.rotation = spin_rate * t
			shard.modulate.a = 1.0 - smoothstep(duration * 0.52, duration, t)
		, 0.0, duration, duration)
		flight.tween_callback(shard.queue_free)


func _damage_health(amount: float) -> void:
	var absorbed := minf(shield, amount)
	shield = maxf(0.0, shield - absorbed)
	super._damage_health(amount - absorbed)
	_update_sauce_phase()


func _begin_chase() -> void:
	if phase in [Phase.DRIFT, Phase.RECOAT]:
		GameAudio.play_sound("鱼起身")
	flop_duration = 0.0
	phase = Phase.CHASE
	time_left = randf_range(chase_min, maxf(chase_min, chase_max))
	wall_normal = Vector2.ZERO


func _aim() -> Vector2:
	var aim := global_position.direction_to(player.global_position)
	if aim.is_zero_approx():
		aim = heading if wall_normal.is_zero_approx() else wall_normal
	# A player hugging the same wall must not make the next dash hit it immediately.
	if not wall_normal.is_zero_approx() and aim.dot(wall_normal) < 0.05:
		aim = (aim.slide(wall_normal) + wall_normal * 0.05).normalized()
	return aim


func _physics_process(delta: float) -> void:
	_update_sauce_phase()
	if not is_instance_valid(_get_chase_target()):
		return
	rise_left = maxf(0, rise_left - delta)
	var walking := phase == Phase.CHASE and rise_left <= 0.0
	var weight := clampf(get_real_velocity().length() / maxf(move_speed, 1.0), 0.0, 1.0) if walking else 0.0
	walk_weight = move_toward(walk_weight, weight, delta * 6.0)
	var previous_step := floori(walk_phase * 2)
	walk_phase = fposmod(walk_phase + delta * walk_weight / walk_cycle, 1.0)
	if walking and previous_step != floori(walk_phase * 2):
		GameAudio.play_sound("鱼脚步")
	flop_elapsed += delta
	if flip_time >= 0.0:
		flip_time += delta
		if flip_time >= _active_flip_seconds():
			flip_time = -1.0
	if rise_left > 0.0:
		time_left -= delta
	elif phase == Phase.CHASE or phase == Phase.AIM:
		time_left -= delta
		var aim := _aim()
		heading = Vector2.from_angle(rotate_toward(heading.angle(), aim.angle(), turn_speed * delta))
		if time_left <= 0.0:
			if phase == Phase.CHASE:
				if recoat_pending and shield <= 0.0:
					GameAudio.play_sound("鱼恢复小跳")
					phase = Phase.RECOAT_LOWER
					time_left = lower_seconds
					drive_velocity = Vector2.ZERO
				else:
					recoat_pending = false
					recovery_dash = max_shield > 0.0 and shield <= 0.0 and sauce_frames != null
					dashes_left = recoat_dash_count if recovery_dash else dash_count
					GameAudio.play_sound("鱼冲刺准备")
					phase = Phase.AIM
					time_left = windup_seconds
				knockback_left = 0.0
				hit_recoil_velocity = Vector2.ZERO
			else:
				_start_dash(aim)
	elif phase == Phase.RECOAT_LOWER:
		time_left -= delta
		if time_left <= 0.0:
			_begin_recoat()
	elif phase == Phase.RECOAT:
		recoat_left = maxf(0.0, recoat_left - delta)
		var interval := (recoat_flop_seconds + recoat_flip_seconds) * recoat_time_scale
		var elapsed := recoat_total - recoat_left
		var round_index := mini(floori(elapsed / interval), recoat_flop_rounds - 1)
		var local_time := elapsed - round_index * interval
		if round_index != recoat_round:
			recoat_round = round_index
			flip_time = -1.0
			recoat_flipped = false
		flop_duration = recoat_flop_seconds * recoat_time_scale
		for beat in 3:
			var beat_time := round_index * interval + slap_times[beat] * flop_duration
			if elapsed - delta < beat_time and elapsed >= beat_time and recoat_left > 0.0:
				GameAudio.play_sound("鱼恢复拍地", "鱼扑腾")
		flop_elapsed = local_time
		_expand_recoat_pool()
		if round_index < recoat_flop_rounds - 1 and local_time >= flop_duration and not recoat_flipped:
			GameAudio.play_sound("鱼翻身")
			recoat_flipped = true
			flip_time = 0.0
			flip_to_left = not fish.flip_h
			flip_slap_pending = false
			heading.x = -heading.x
			last_dash = heading
		if recoat_left <= 0.0:
			_update_sauce_phase()
			if sauce_amount >= 0.999:
				GameAudio.play_sound("鱼恢复完成")
				shield = max_shield
				recovery_dash = false
				_begin_chase()
				rise_duration = rise_seconds
				rise_left = rise_duration
	var previous_progress := hop_progress
	_update_facing()
	hop_step = Vector2.ZERO
	if phase in [Phase.AIM, Phase.RECOAT_LOWER] and hop_progress > previous_progress:
		if previous_progress == 0.0:
			var reach := recoat_hop_distance if phase == Phase.RECOAT_LOWER else hop_distance
			var distance := minf(reach, global_position.distance_to(player.global_position) * 0.5)
			hop_vector = _aim() * distance
		hop_step = hop_vector * (hop_progress - previous_progress) / delta
	var start := global_position
	if phase == Phase.DASH or phase == Phase.DRIFT:
		_integrate_drive(delta)
	super._physics_process(delta)
	_update_sauce_trail(global_position - start)
	if health <= 0.0 or phase not in [Phase.DASH, Phase.DRIFT]:
		return

	var blocked := false
	for i in get_slide_collision_count():
		var hit := get_slide_collision(i)
		if hit.get_collider() is StaticBody2D and drive_velocity.dot(hit.get_normal()) < -0.001:
			# Preserve tangential speed and soften the normal impact.
			wall_normal = hit.get_normal()
			var impact := -drive_velocity.dot(wall_normal)
			if impact > rise_speed:
				GameAudio.play_sound("鱼撞墙", "", 180)
			drive_velocity = drive_velocity.slide(wall_normal)
			if phase == Phase.DASH and dashes_left > 1 and heading.dot(wall_normal) < 0:
				# Carry a head-on impact into the turn instead of bouncing backwards.
				var tangent := _corner_direction()
				if drive_velocity.dot(tangent) >= 0.0:
					drive_velocity += tangent * impact * wall_restitution
			blocked = true
	var distance_moved := global_position.distance_to(start)
	if phase == Phase.DRIFT:
		if dashes_left == 0:
			if drive_velocity.length() <= rise_speed:
				if recovery_dash and shield <= 0.0:
					recovery_dash = false
					recoat_pending = true
					_begin_chase()
					rise_duration = rise_seconds
					rise_left = rise_duration
					time_left = rise_duration + recoat_walk_seconds
				else:
					recovery_dash = false
					_begin_chase()
					rise_duration = rise_seconds
					rise_left = rise_duration
		else:
			_steer(delta, global_position - start)
		_update_facing()
	else:
		dash_travelled += distance_moved
		var spent := flop_elapsed >= flop_duration and drive_velocity.length() < 1.0
		if blocked or spent or dash_travelled >= dash_distance or _wall_ahead(delta):
			dashes_left -= 1
			yaw_speed = 0.0
			GameAudio.play_sound("鱼漂移")
			phase = Phase.DRIFT
			turn_elapsed = 0.0
			slap_turn_left = 0.0
			locked_aim = Vector2.ZERO
			next_slap = 0
			flop_elapsed = 0.0
			flop_duration = drift_flop_seconds if dashes_left > 0 else 0.0


func _update_sauce_trail(displacement: Vector2) -> void:
	if shield <= 0.0 or health <= 0.0:
		if is_instance_valid(sauce_trail):
			sauce_trail.connect_next = false
		trail_previous = Vector2.INF
		trail_distance = 0.0
		return
	var shadow := walk_wobble.shadow
	var point := shadow.global_position
	if trail_previous == Vector2.INF:
		trail_previous = point
		return
	if displacement.length_squared() < 0.01:
		trail_previous = point
		return
	var extent := shadow.texture.get_size() * shadow.global_scale.abs() * sauce_trail_shadow_ratio
	var spacing := maxf(12.0, extent.y * 0.26)
	trail_distance = minf(trail_distance, spacing)
	var segment := point - trail_previous
	var length := segment.length()
	if length > 200.0:
		if is_instance_valid(sauce_trail):
			sauce_trail.connect_next = false
		trail_previous = point
		trail_distance = 0.0
		return
	while trail_distance + length >= spacing:
		var step := spacing - trail_distance
		var center := trail_previous + segment.normalized() * step
		_spawn_sauce_trail(center, extent, shadow.texture, displacement.normalized())
		trail_previous = center
		segment = point - center
		length = segment.length()
		trail_distance = 0.0
	trail_distance += length
	trail_previous = point


func _spawn_sauce_trail(center: Vector2, extent: Vector2, texture: Texture2D, direction: Vector2) -> void:
	if not is_instance_valid(sauce_trail):
		sauce_trail = SAUCE_TRAIL.new()
		sauce_trail.name = "SauceTrail"
		sauce_trail.top_level = true
		sauce_trail.z_as_relative = false
		sauce_trail.z_index = -4
		sauce_trail.texture = texture
		sauce_trail.lifetime = sauce_trail_lifetime
		sauce_trail.fade_seconds = sauce_trail_fade
		sauce_trail.sauce_color = sauce_trail_color
		sauce_trail.rim_color = sauce_trail_rim
		sauce_trail.glint_color = sauce_trail_glint
		sauce_trail.gloss = sauce_trail_gloss
		sauce_trail.opacity = sauce_trail_opacity
		sauce_trail.slow_fraction = sauce_trail_slow_percent / 100.0
		sauce_trail.groove_width = sauce_trail_groove_width
		sauce_trail.groove_strength = sauce_trail_groove_strength
		add_child(sauce_trail)
		sauce_trail.global_position = Vector2.ZERO
	sauce_trail.deposit(center, extent, direction)


func _expand_recoat_pool() -> void:
	if health <= 0.0 or recoat_sauce_growth <= 0.0:
		return
	var progress := flop_elapsed / flop_duration
	var beats := float(recoat_round * 3)
	for i in 3:
		beats += smoothstep(slap_times[i], minf(1.0, slap_times[i] + 0.24), progress)
	if beats <= 0.0:
		return
	if recoat_pool.is_empty() or not is_instance_valid(sauce_trail):
		var shadow := walk_wobble.shadow
		var extent := shadow.texture.get_size() * shadow.global_scale.abs() * sauce_trail_shadow_ratio
		recoat_pool_radius = extent * 0.5
		if is_instance_valid(sauce_trail):
			sauce_trail.connect_next = false
		_spawn_sauce_trail(shadow.global_position, extent, shadow.texture, Vector2.ZERO)
		sauce_trail.connect_next = false
		recoat_pool = sauce_trail.samples.back()
	# Expand one stationary impression, without stacking separate rings.
	recoat_pool.radius = recoat_pool_radius * minf(beats, 1.0) + Vector2.ONE * beats * recoat_sauce_growth
	sauce_trail.shape_pool(recoat_pool, beats, recoat_sauce_growth, recoat_sauce_variation)
	recoat_pool.time = sauce_trail.elapsed
	recoat_pool.start_time = sauce_trail.elapsed
	recoat_pool.expires = sauce_trail.elapsed + sauce_trail.lifetime


func _begin_recoat() -> void:
	GameAudio.play_sound("鱼恢复落地")
	recoat_pool = {}
	recoat_pending = false
	phase = Phase.RECOAT
	drive_velocity = Vector2.ZERO
	var original_duration := recoat_flop_seconds * recoat_flop_rounds + recoat_flip_seconds * (recoat_flop_rounds - 1)
	recoat_total = recoat_duration
	recoat_time_scale = recoat_total / original_duration
	recoat_left = recoat_total
	recoat_round = 0
	recoat_flipped = false
	flop_elapsed = 0.0
	flop_duration = recoat_flop_seconds * recoat_time_scale
	_update_sauce_phase()


func _wall_ahead(delta: float) -> bool:
	var speed := drive_velocity.length()
	if speed < 1.0:
		return false
	var stop := speed * speed / (2.0 * brake_force)
	var hit := KinematicCollision2D.new()
	var motion := drive_velocity.normalized() * (stop + wall_brake_margin + speed * delta)
	if not test_move(global_transform, motion, hit) or not hit.get_collider() is StaticBody2D:
		return false
	if drive_velocity.normalized().dot(hit.get_normal()) >= -0.02:
		return false
	return true


func _start_dash(aim: Vector2) -> void:
	GameAudio.play_sound("鱼冲刺")
	flop_elapsed = 0.0
	flop_duration = dash_flop_seconds if phase == Phase.DRIFT else 0.0
	next_slap = 0
	if phase != Phase.DRIFT:
		drive_velocity = aim * dash_speed
	elif flop_duration <= 0.0:
		drive_velocity += aim * dash_speed * relaunch_ratio
	phase = Phase.DASH
	heading = aim
	last_dash = heading
	dash_travelled = 0.0
	wall_normal = Vector2.ZERO


func _corner_direction() -> Vector2:
	if wall_normal.is_zero_approx() or heading.dot(wall_normal) >= 0.0:
		return heading
	# Carry forward motion along the wall instead of pushing into it.
	var tangent := wall_normal.orthogonal()
	if tangent.dot(_aim()) < 0:
		tangent = -tangent
	return tangent


func _steer(delta: float, displacement: Vector2) -> void:
	turn_elapsed += delta
	var grace := smoothstep(aim_lock_seconds * 0.5, aim_lock_seconds, turn_elapsed)
	if turn_elapsed >= aim_lock_seconds and locked_aim.is_zero_approx():
		locked_aim = _aim()
	var aim := _aim() if locked_aim.is_zero_approx() else locked_aim
	# Angular inertia carries the nose past the target before damping settles it.
	var error := heading.angle_to(aim)
	# Turning while advancing changes the bearing even for a stationary target.
	var offset := player.global_position - global_position
	var bearing_rate := (offset + displacement).angle_to(offset) / delta
	var relative_yaw := yaw_speed - 0.45 * clampf(bearing_rate, -1.0, 1.0) * (1.0 - grace)
	var torque := steering_response * (steering_response * error - 2.0 * steering_damping * relative_yaw)
	var speed_ratio := clampf(drive_velocity.length() / dash_speed, 0, 1)
	var authority := 1.0 / (1.0 + speed_ratio * speed_ratio)
	var max_torque := deg_to_rad(drift_turn_acceleration) * authority
	torque = clampf(torque, -max_torque, max_torque)
	var limit := deg_to_rad(drift_turn_speed)
	yaw_speed = clampf(yaw_speed + torque * delta, -limit, limit)
	var arc := displacement.length() / turning_radius
	# A stranded fish can pivot on its tail during the recoil of a slap.
	if slap_turn_left > 0.0:
		slap_turn_left = maxf(0.0, slap_turn_left - delta)
		arc = maxf(arc, limit * delta * smoothstep(0.0, 0.10, slap_turn_left))
	heading = heading.rotated(clampf(yaw_speed * delta, -arc, arc)).normalized()
	var needs_flip := flip_seconds > 0.0 and absf(heading.x) > 0.04 and fish.flip_h != (heading.x < 0.0)
	if needs_flip or flip_time >= 0.0 or drive_velocity.length() > dash_speed * exit_speed_ratio:
		return
	var tolerance := lerpf(aim_tolerance, maxf(aim_tolerance, relaxed_aim_tolerance), grace)
	var lined_up := absf(heading.angle_to(aim)) <= deg_to_rad(tolerance)
	var settled := absf(relative_yaw) < steering_response * 0.12 or offset.length() < turning_radius * 2.0
	if lined_up and (settled or grace >= 0.5):
		_start_dash(heading)


func _turn_slap(impulse: float) -> void:
	var direction := _corner_direction()
	if turn_elapsed >= drift_flop_seconds and drive_velocity.length() < corner_speed * 0.55:
		slap_turn_left = 0.32
		var target := _aim() if locked_aim.is_zero_approx() else locked_aim
		direction = direction.slerp(target, 0.5)
	drive_velocity += direction * impulse


func _apply_slaps() -> void:
	if flip_time >= 0.0:
		if flip_slap_pending and _flip_progress() >= 0.30:
			_turn_slap(turn_impulse)
			flip_slap_pending = false
		next_slap = 3
		return
	if phase == Phase.DRIFT and dashes_left > 0 and flop_elapsed >= flop_duration and drive_velocity.length() < corner_speed * 0.55:
		flop_elapsed = 0.0
		flop_duration = drift_flop_seconds
		next_slap = 0
	if flop_duration <= 0.0:
		# A disabled drift animation must not strand a stationary fish.
		if phase == Phase.DRIFT and dashes_left > 0 and drive_velocity.is_zero_approx():
			_turn_slap(turn_impulse)
		return
	while next_slap < 3 and flop_elapsed >= slap_times[next_slap] * flop_duration:
		GameAudio.play_sound("鱼扑腾")
		var strength := 1.0 if next_slap == 0 else (0.58 if next_slap == 1 else 0.24)
		if phase == Phase.DASH:
			var impulse := dash_speed * relaunch_ratio if next_slap == 0 else flop_impulse * strength
			drive_velocity += heading * impulse
		elif dashes_left > 0:
			var power := 1.0 - 0.85 * smoothstep(corner_speed, corner_speed * 2.5, drive_velocity.length())
			_turn_slap(turn_impulse * strength * power)
		next_slap += 1


func _integrate_drive(delta: float) -> void:
	if phase == Phase.DRIFT and dashes_left == 0:
		drive_velocity = drive_velocity.move_toward(Vector2.ZERO, brake_force * delta)
		return
	_apply_slaps()
	var speed := drive_velocity.length()
	var forward := drive_velocity.normalized() if speed > 0.001 else heading
	if phase == Phase.DRIFT:
		# Brake along the actual path. Limited lateral force makes the path turn
		# more slowly than the body at high speed (turn radius = v² / a).
		# Redirect existing momentum along a nearby wall.
		var near_wall := KinematicCollision2D.new()
		if dashes_left > 0 and test_move(global_transform, heading * (wall_brake_margin + speed * delta), near_wall):
			if near_wall.get_collider() is StaticBody2D and heading.dot(near_wall.get_normal()) < -0.02:
				wall_normal = near_wall.get_normal()
		elif heading.dot(wall_normal) >= 0.0:
			wall_normal = Vector2.ZERO
		var slip := forward.angle_to(_corner_direction())
		var grip := lerpf(corner_grip, lateral_grip, smoothstep(corner_speed, corner_speed * 2.5, speed))
		var grip_angle := grip * delta / maxf(speed, 1.0)
		forward = forward.rotated(clampf(slip, -grip_angle, grip_angle))
		var braking := lerpf(minf(slide_friction, brake_force), brake_force, smoothstep(corner_speed, corner_speed * 2.0, speed))
		drive_velocity = forward * maxf(0.0, speed - braking * delta)
	else:
		drive_velocity = drive_velocity.move_toward(Vector2.ZERO, slide_friction * delta)


func _get_chase_velocity() -> Vector2:
	if phase == Phase.RECOAT:
		return Vector2.ZERO
	if rise_left > 0.0:
		drive_velocity = drive_velocity.move_toward(Vector2.ZERO, slide_friction * get_physics_process_delta_time())
		return drive_velocity
	if phase in [Phase.DRIFT, Phase.DASH]:
		return drive_velocity
	if phase in [Phase.AIM, Phase.RECOAT_LOWER]:
		drive_velocity = hop_step
		return hop_step
	var target := heading * move_speed * (1.0 - weapon_status.slow_fraction)
	drive_velocity = drive_velocity.move_toward(target, chase_acceleration * get_physics_process_delta_time())
	return drive_velocity


func _active_flip_seconds() -> float:
	return recoat_flip_seconds * recoat_time_scale if phase == Phase.RECOAT else flip_seconds


func _flip_progress() -> float:
	# Keep the authored slap and landing keys while stretching the airborne section.
	var t := clampf(flip_time / maxf(0.001, _active_flip_seconds()), 0.0, 1.0)
	var takeoff := (1.0 - flip_air_ratio) * 0.625
	var landing := takeoff + flip_air_ratio
	if t < takeoff:
		return remap(t, 0.0, takeoff, 0.0, 0.30)
	if t < landing:
		return remap(t, takeoff, landing, 0.30, 0.82)
	return remap(t, landing, 1.0, 0.82, 1.0)


func _update_facing() -> void:
	var amount := 0.0
	var facing := heading
	var clip := &"idle"
	var rate := 1.0
	if phase in [Phase.DASH, Phase.DRIFT, Phase.RECOAT]:
		clip = &"dash"
		amount = 1.0
	elif rise_left > 0.0:
		clip = &"recover"
		rate = rise_seconds / rise_duration
		amount = rise_left / rise_duration
		facing = last_dash
	elif phase == Phase.RECOAT_LOWER:
		clip = &"prepare"
		amount = 1.0 - clampf(time_left / maxf(lower_seconds, 0.001), 0.0, 1.0)
	elif phase == Phase.AIM:
		var duration := maxf(0.001, minf(lower_seconds, windup_seconds))
		if time_left <= duration:
			clip = &"prepare"
			rate = lower_seconds / duration
			amount = 1.0 - time_left / duration

	# Land just before takeoff into the dash. Recover plays the same poses grounded.
	hop_progress = clampf(amount / 0.9, 0.0, 1.0) if clip == &"prepare" else 0.0
	var height := recoat_hop_height if phase == Phase.RECOAT_LOWER else hop_height
	lift = 4.0 * height * hop_progress * (1.0 - hop_progress)
	# Only compress playback when the pause is shorter than the authored clip.
	if fish.animation != clip:
		fish.play(clip, rate)
	var mirror := -1.0 if facing.x < 0 else 1.0
	var left := mirror < 0
	var turn := 0.0
	if phase == Phase.RECOAT:
		if flip_time >= 0.0:
			turn = _flip_progress()
			left = flip_to_left if turn >= 0.82 else not flip_to_left
		else:
			left = fish.flip_h
	elif phase != Phase.DRIFT or dashes_left == 0 or flip_seconds <= 0.0:
		flip_time = -1.0
	else:
		# Commit to one slap even if steering oscillates around vertical.
		if flip_time < 0.0 and fish.flip_h != left and absf(facing.x) > 0.04:
			flip_time = 0.0
			GameAudio.play_sound("鱼翻身")
			flip_slap_pending = true
			flip_to_left = left
		if flip_time >= 0.0:
			turn = _flip_progress()
			left = flip_to_left if turn >= 0.82 else not flip_to_left
		else:
			left = fish.flip_h
	var flipped := fish.flip_h != left
	sprite.flip_h = left
	shadow_offset = upright_shadow_offset.lerp(dash_shadow_offset, amount)
	var limit := deg_to_rad(max_dash_tilt)
	var bank := mirror * facing.normalized().y * limit * amount
	# Sample once per pose using the physics clock. Keep contact geometry stable.
	flop_lift = 0.0
	var kick := 0.0
	bend_angle = 0.0
	if flop_elapsed < flop_duration:
		var t := flop_elapsed / flop_duration
		if flop_bend_curve and clip == &"dash":
			bend_angle = deg_to_rad(flop_bend) * clampf(flop_bend_curve.sample(t), -1.0, 1.0)
		if flop_height_curve:
			flop_lift = maxf(0.0, flop_height_curve.sample(t)) * flop_height
		if flop_pitch_curve:
			kick = mirror * flop_pitch_curve.sample(t) * deg_to_rad(flop_pitch)
	spin = 0.0
	roll = 1.0
	var visual_bank := bank
	if flip_time >= 0.0:
		# Spin nose-up around the visible center. Restore dorsal-up on landing.
		var air := clampf((turn - 0.30) / 0.52, 0.0, 1.0)
		var arc := 4.0 * air * (1.0 - air)
		var blend := smoothstep(0.0, 0.12, turn) * (1.0 - smoothstep(0.82, 1.0, turn))
		flop_lift = lerpf(flop_lift, flip_height * arc, blend)
		if flip_bend_curve:
			bend_angle = lerpf(bend_angle, deg_to_rad(flip_bend) * flip_bend_curve.sample(turn), blend)
		var side := -1.0 if flip_to_left else 1.0
		if turn < 0.82:
			spin = side * PI * smoothstep(0.0, 1.0, air)
			# Show the edge briefly on descent, then reveal the opposite flank.
			roll = cos(PI * smoothstep(0.56, 0.96, air))
			if absf(roll) < 0.12:
				roll = -0.12 if roll < 0 else 0.12
		visual_bank = side * facing.y * limit * (2.0 * smoothstep(0.24, 0.86, turn) - 1.0)
		kick *= 1.0 - blend
	elif phase == Phase.DRIFT and fish.flip_h != (mirror < 0):
		visual_bank = -bank
	fish.material.set_shader_parameter(&"roll", roll)
	fish.material.set_shader_parameter(&"bend", bend_angle)
	fish.rotation = clampf(visual_bank + kick, -limit, limit) + spin
	_apply_walk(clip == &"idle", mirror)
	_align_feet()
	if flipped:
		fish.reset_physics_interpolation()
	var shadow := walk_wobble.shadow
	walk_wobble.shadow_rest_scale = upright_shadow_scale.lerp(dash_shadow_scale, amount)
	walk_wobble.shadow_rest_scale.x *= 1.0 - 0.55 * absf(sin(spin))
	shadow.scale = walk_wobble.shadow_rest_scale * Vector2(1.0 + walk_wobble.current_squash, 1.0)


func _apply_walk(upright: bool, mirror: float) -> void:
	head_angle = 0.0
	var squash := walk_wobble.current_squash
	squash_gradient = 0.0
	if upright and walk_weight > 0.0 and sway_curve and step_curve:
		var body := sway_curve.sample(walk_phase)
		var head := sway_curve.sample(fposmod(walk_phase - head_delay, 1.0))
		fish.rotation = deg_to_rad(walk_tilt) * body * walk_weight
		head_angle = deg_to_rad(walk_bend_degrees) * head * walk_weight * mirror
		squash_center = squash_pivot.position - walk_wobble.rest_position
		var reach := upright_height * 0.5 + absf(squash_center.y) - squash_free_radius
		if reach > 0.0:
			squash_gradient = step_curve.sample(walk_phase) * walk_squash * walk_weight / reach
	fish.material.set_shader_parameter(&"squash_free_radius", squash_free_radius)
	fish.material.set_shader_parameter(&"squash_center", squash_center)
	fish.material.set_shader_parameter(&"squash_gradient", squash_gradient)
	fish.scale = walk_wobble.rest_scale * Vector2(1.0 + squash, 1.0 - squash)
	# Preserve the length of the spine and leave room for the inside of the bend.
	var usable := upright_height - head_sway_guard
	arc_length = maxf(usable - upright_height * straight_tail_ratio, absf(head_angle) * 155.0)
	arc_base_y = arc_length + head_sway_guard - upright_height * 0.5
	arc_radius = arc_length / head_angle if absf(head_angle) > 0.001 else 0.0
	fish.material.set_shader_parameter(&"walk_arc", Vector4(arc_base_y, arc_radius, head_angle, arc_length))


func _walk_point(point: Vector2) -> Vector2:
	var offset := point - squash_center
	var distance_outside := maxf(0.0, absf(offset.y) - squash_free_radius)
	var amount := squash_gradient * distance_outside
	point.x += offset.x * amount
	point.y -= signf(offset.y) * distance_outside * amount
	var along := arc_base_y - point.y
	if arc_radius == 0.0 or along <= 0.0:
		return point
	var angle := minf(along, arc_length) / arc_radius
	var center := Vector2(arc_radius, arc_base_y)
	var section := Vector2(point.x - arc_radius, -maxf(0.0, along - arc_length))
	return center + section.rotated(angle)


func _align_feet() -> void:
	var texture := fish.sprite_frames.get_frame_texture(fish.animation, fish.frame)
	if not texture:
		return
	pose_index = texture.get_meta(&"pose", 0)
	if fish.sprite_frames == sauce_frames:
		var clean := normal_frames.get_frame_texture(fish.animation, fish.frame) as AtlasTexture
		fish.material.set_shader_parameter(&"clean_frame", clean.atlas)
	if not outlines.has(texture):
		outlines[texture] = _visible_outline(texture)
	var contour := _deform_outline(outlines[texture])
	var bottom := -INF
	var mirror := -1.0 if fish.flip_h else 1.0
	var vertical := Vector2(sin(fish.rotation) * mirror, cos(fish.rotation)) * fish.scale
	for point: Vector2 in contour:
		bottom = maxf(bottom, vertical.dot(point))
	if is_finite(bottom):
		fish.position.x = bend_center.y * fish.scale.y * sin(fish.rotation) if pose_index == 4 else 0.0
		if pose_index == 0 and fish.animation == &"idle":
			var tail := _walk_point(Vector2(0, upright_height * 0.5))
			tail.x *= mirror
			fish.position.x = -(tail * fish.scale).rotated(fish.rotation).x
		fish.position.y = -bottom - lift - flop_lift
		var pose: Transform2D = $FootPivot.transform * fish.transform
		pose.x *= mirror
		_update_collision(texture, pose)
		if pose_index == 0 and fish.animation == &"idle":
			walk_wobble.shadow.position = upright_shadow_offset
			return
		var left := INF
		var right := -INF
		for point: Vector2 in contour:
			var x := (pose * point).x
			left = minf(left, x)
			right = maxf(right, x)
		walk_wobble.shadow.position = shadow_offset + Vector2((left + right) * 0.5, 0)


func _deform_outline(contour: PackedVector2Array) -> PackedVector2Array:
	if pose_index == 0 and (arc_radius != 0.0 or squash_gradient != 0.0):
		contour = contour.duplicate()
		for i in contour.size():
			contour[i] = _walk_point(contour[i])
		return contour
	if (absf(bend_angle) > 0.001 or roll != 1.0) and pose_index == 4:
		# Forward form of fish_bend.gdshader for floor contact and shadow centering.
		contour = contour.duplicate()
		var radius := half_length / bend_angle if absf(bend_angle) > 0.001 else 0.0
		for i in contour.size():
			var p := contour[i] - bend_center
			if radius != 0.0:
				var angle := p.x / radius
				p = Vector2(sin(angle) * (radius - p.y), radius - cos(angle) * (radius - p.y))
			contour[i] = bend_center + Vector2(p.x, p.y * roll)
	return contour


func _update_collision(texture: Texture2D, pose: Transform2D) -> void:
	if last_head_cut != upright_head_cut:
		var upright := fish.sprite_frames.get_frame_texture(&"idle", 0)
		collision_frames.erase(upright)
		last_head_cut = upright_head_cut
	if last_inset != collision_inset:
		collision_frames.clear()
		last_inset = collision_inset
	if not collision_frames.has(texture):
		collision_frames[texture] = _visible_outline(texture, true)
	var body := $CollisionPolygon2D as CollisionPolygon2D
	var contact := $ContactAttackArea/CollisionPolygon2D as CollisionPolygon2D
	# Rotation and translation alone do not require convex decomposition.
	var angle: float = $FootPivot.rotation + fish.rotation
	body.transform = Transform2D(angle, pose.origin)
	contact.transform = body.transform
	var scale_xy := fish.scale * Vector2(-1.0 if fish.flip_h else 1.0, 1.0)
	var local := Transform2D.IDENTITY.scaled(scale_xy)
	if $FootPivot.scale != Vector2.ONE:
		local = body.transform.affine_inverse() * pose
	var polygon := local * _deform_outline(collision_frames[texture])
	if body.polygon != polygon:
		body.polygon = polygon
		contact.polygon = polygon


func _visible_outline(texture: Texture2D, for_collision := false) -> PackedVector2Array:
	var image: Image
	var offset := -texture.get_size() * 0.5
	if texture is AtlasTexture:
		image = texture.atlas.get_image()
		if image.is_compressed():
			image.decompress()
		image = image.get_region(Rect2i(texture.region))
		offset += texture.margin.position
	else:
		image = texture.get_image()
	var mask := BitMap.new()
	mask.create_from_image_alpha(image, 0.0)
	var points := PackedVector2Array()
	if for_collision:
		var largest := 0.0
		for path in mask.opaque_to_polygons(Rect2i(Vector2i.ZERO, image.get_size()), 2.5):
			for part in Geometry2D.offset_polygon(path, -collision_inset, Geometry2D.JOIN_SQUARE):
				var area := 0.0
				for i in part.size():
					area += part[i - 1].cross(part[i])
				if absf(area) > largest:
					largest = absf(area)
					points = part
		if texture.get_meta(&"pose", 0) == 0 and upright_head_cut > 0.0:
			var cut := image.get_used_rect().position.y + upright_head_cut
			var keep := PackedVector2Array([Vector2(0, cut), Vector2(image.get_width(), cut),
				Vector2(image.get_size()), Vector2(0, image.get_height())])
			var clipped := Geometry2D.intersect_polygons(points, keep)
			if not clipped.is_empty():
				points = clipped[0]
		# Remove tiny bevels introduced by the offset before convex decomposition.
		for i in range(points.size() - 1, -1, -1):
			if points.size() <= 3:
				break
			var nearest := Geometry2D.get_closest_point_to_segment(points[i], points[i - 1], points[(i + 1) % points.size()])
			if nearest.distance_to(points[i]) < 1.5:
				points.remove_at(i)
		# Subdivide long edges so they follow the bent spine instead of cutting across it.
		var result := PackedVector2Array()
		for i in points.size():
			var edge := points[i] - points[i - 1]
			var steps := 1
			if texture.get_meta(&"pose", 0) == 4:
				steps = maxi(1, ceili(absf(edge.x) / 40.0))
			elif texture.get_meta(&"pose", 0) == 0:
				steps = maxi(1, ceili(absf(edge.y) / 24.0))
			for j in steps:
				result.append(offset + points[i - 1].lerp(points[i], float(j) / steps))
		return result
	for polygon in mask.opaque_to_polygons(Rect2i(Vector2i.ZERO, image.get_size()), 0.25):
		points.append_array(polygon)
	return Transform2D(0, offset) * Geometry2D.convex_hull(points)


func recoil_after_hit(_offset_to_target: Vector2) -> void:
	# Contact damage never reverses the fish.
	pass


func _set_knockback(impulse: Vector2) -> void:
	if phase == Phase.CHASE or health <= 0:
		super._set_knockback(impulse)
	elif phase in [Phase.DASH, Phase.DRIFT]:
		var limit := maxf(drive_velocity.length(), drift_knockback_speed_limit)
		var kick := impulse * drift_knockback_multiplier / get_weight()
		drive_velocity = (drive_velocity + kick).limit_length(limit)
