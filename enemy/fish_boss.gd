extends "res://enemy/slime.gd"

enum Phase { CHASE, AIM, DASH, DRIFT }
enum Appearance { NORMAL, SAUCE }

@export_group("酱汁状态")
@export var initial_appearance := Appearance.NORMAL
@export var sauce_frames: SpriteFrames = preload("res://enemy/fish_sauce_frames.tres")
@export var enable_sauce_phase := true
@export_range(0.0, 1.0, 0.01) var sauce_health_ratio := 0.5
var appearance := Appearance.NORMAL

@onready var fish: AnimatedSprite2D = $FootPivot/Fish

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
var locked_aim := Vector2.ZERO


func _duration(clip: StringName) -> float:
	var frames := fish.sprite_frames
	var units := 0.0
	for i in frames.get_frame_count(clip):
		units += frames.get_frame_duration(clip, i)
	return units / maxf(0.001, frames.get_animation_speed(clip) * fish.speed_scale)


func _ready() -> void:
	if initial_appearance == Appearance.SAUCE and sauce_frames:
		fish.sprite_frames = sauce_frames
		appearance = Appearance.SAUCE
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
	var dash := fish.sprite_frames.get_frame_texture(&"dash", 0) as AtlasTexture
	var region := dash.region
	bend_center = dash.margin.position + region.size * 0.5 - dash.get_size() * 0.5
	half_length = region.size.x * 0.5
	fish.material.set_shader_parameter(&"frame_px", Vector4(region.position.x, region.position.y, region.size.x, region.size.y))


func _update_sauce_phase() -> void:
	if appearance == Appearance.SAUCE or not enable_sauce_phase or not sauce_frames:
		return
	if health <= 0 or health > max_health * sauce_health_ratio:
		return
	var clip := fish.animation
	var frame := fish.frame
	var progress := fish.frame_progress
	var speed := fish.get_playing_speed()
	fish.frame_changed.disconnect(_align_feet)
	fish.sprite_frames = sauce_frames
	appearance = Appearance.SAUCE
	_update_bend_geometry()
	fish.play(clip, speed / fish.speed_scale if fish.speed_scale != 0.0 else 1.0)
	fish.set_frame_and_progress(frame, progress)
	fish.frame_changed.connect(_align_feet)
	_align_feet()


func _begin_chase() -> void:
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
	flop_elapsed += delta
	if flip_time >= 0.0:
		flip_time += delta
		if flip_time >= flip_seconds:
			flip_time = -1.0
	if rise_left > 0.0:
		time_left -= delta
	elif phase == Phase.CHASE or phase == Phase.AIM:
		time_left -= delta
		var aim := _aim()
		heading = Vector2.from_angle(rotate_toward(heading.angle(), aim.angle(), turn_speed * delta))
		if time_left <= 0.0:
			if phase == Phase.CHASE:
				dashes_left = dash_count
				phase = Phase.AIM
				time_left = windup_seconds
				knockback_left = 0.0
				hit_recoil_velocity = Vector2.ZERO
			else:
				_start_dash(aim)
	var previous_progress := hop_progress
	_update_facing()
	hop_step = Vector2.ZERO
	if phase == Phase.AIM and hop_progress > previous_progress:
		if previous_progress == 0.0:
			var distance := minf(hop_distance, global_position.distance_to(player.global_position) * 0.5)
			hop_vector = _aim() * distance
		hop_step = hop_vector * (hop_progress - previous_progress) / delta
	var start := global_position
	if phase == Phase.DASH or phase == Phase.DRIFT:
		_integrate_drive(delta)
	super._physics_process(delta)
	if health <= 0.0 or phase not in [Phase.DASH, Phase.DRIFT]:
		return

	var blocked := false
	for i in get_slide_collision_count():
		var hit := get_slide_collision(i)
		if hit.get_collider() is StaticBody2D and drive_velocity.dot(hit.get_normal()) < -0.001:
			# Preserve tangential speed and soften the normal impact.
			wall_normal = hit.get_normal()
			var impact := -drive_velocity.dot(wall_normal)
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
			phase = Phase.DRIFT
			turn_elapsed = 0.0
			locked_aim = Vector2.ZERO
			next_slap = 0
			flop_elapsed = 0.0
			flop_duration = drift_flop_seconds if dashes_left > 0 else 0.0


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
	flop_elapsed = 0.0
	flop_duration = dash_flop_seconds if phase == Phase.DRIFT else 0.0
	next_slap = 0
	if phase != Phase.DRIFT:
		drive_velocity = aim * dash_speed * (1.0 - weapon_status.slow_fraction)
	elif flop_duration <= 0.0:
		drive_velocity += aim * dash_speed * relaunch_ratio * (1.0 - weapon_status.slow_fraction)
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
	# Use actual travel after collision resolution, never the commanded speed.
	var arc := displacement.length() / turning_radius
	heading = heading.rotated(clampf(yaw_speed * delta, -arc, arc)).normalized()
	if flip_time >= 0.0 or drive_velocity.length() > dash_speed * exit_speed_ratio:
		return
	var tolerance := lerpf(aim_tolerance, maxf(aim_tolerance, relaxed_aim_tolerance), grace)
	var lined_up := absf(heading.angle_to(aim)) <= deg_to_rad(tolerance)
	var settled := absf(relative_yaw) < steering_response * 0.12 or offset.length() < turning_radius * 2.0
	if lined_up and (settled or grace >= 0.5):
		_start_dash(heading)


func _apply_slaps() -> void:
	var slow := 1.0 - weapon_status.slow_fraction
	if flip_time >= 0.0:
		if flip_slap_pending and _flip_progress() >= 0.30:
			drive_velocity += _corner_direction() * turn_impulse * slow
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
			drive_velocity = _corner_direction() * turn_impulse * slow
		return
	while next_slap < 3 and flop_elapsed >= slap_times[next_slap] * flop_duration:
		var strength := 1.0 if next_slap == 0 else (0.58 if next_slap == 1 else 0.24)
		if phase == Phase.DASH:
			var impulse := dash_speed * relaunch_ratio if next_slap == 0 else flop_impulse * strength
			drive_velocity += heading * impulse * slow
		elif dashes_left > 0:
			var power := 1.0 - 0.85 * smoothstep(corner_speed, corner_speed * 2.5, drive_velocity.length())
			drive_velocity += _corner_direction() * turn_impulse * strength * power * slow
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
	if rise_left > 0.0:
		drive_velocity = drive_velocity.move_toward(Vector2.ZERO, slide_friction * get_physics_process_delta_time())
		return drive_velocity
	if phase in [Phase.DRIFT, Phase.DASH]:
		return drive_velocity
	if phase == Phase.AIM:
		drive_velocity = hop_step
		return hop_step
	var target := heading * move_speed * (1.0 - weapon_status.slow_fraction)
	drive_velocity = drive_velocity.move_toward(target, chase_acceleration * get_physics_process_delta_time())
	return drive_velocity


func _flip_progress() -> float:
	# Keep the authored slap and landing keys while stretching the airborne section.
	var t := clampf(flip_time / flip_seconds, 0.0, 1.0)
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
	if phase == Phase.DASH or phase == Phase.DRIFT:
		clip = &"dash"
		amount = 1.0
	elif rise_left > 0.0:
		clip = &"recover"
		rate = rise_seconds / rise_duration
		amount = rise_left / rise_duration
		facing = last_dash
	elif phase == Phase.AIM:
		var duration := maxf(0.001, minf(lower_seconds, windup_seconds))
		if time_left <= duration:
			clip = &"prepare"
			rate = lower_seconds / duration
			amount = 1.0 - time_left / duration

	# Land just before takeoff into the dash. Recover plays the same poses grounded.
	hop_progress = clampf(amount / 0.9, 0.0, 1.0) if clip == &"prepare" else 0.0
	lift = 4.0 * hop_height * hop_progress * (1.0 - hop_progress)
	# Only compress playback when the pause is shorter than the authored clip.
	if fish.animation != clip:
		fish.play(clip, rate)
	var mirror := -1.0 if facing.x < 0 else 1.0
	var left := mirror < 0
	var turn := 0.0
	if phase != Phase.DRIFT or dashes_left == 0 or flip_seconds <= 0.0:
		flip_time = -1.0
	else:
		# Commit to one slap even if steering oscillates around vertical.
		if flip_time < 0.0 and fish.flip_h != left and absf(facing.x) > 0.04:
			flip_time = 0.0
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
	_align_feet()
	if flipped:
		fish.reset_physics_interpolation()
	var shadow := walk_wobble.shadow
	walk_wobble.shadow_rest_scale = upright_shadow_scale.lerp(dash_shadow_scale, amount)
	walk_wobble.shadow_rest_scale.x *= 1.0 - 0.55 * absf(sin(spin))
	shadow.scale = walk_wobble.shadow_rest_scale * Vector2(1.0 + walk_wobble.current_squash, 1.0)


func _align_feet() -> void:
	var texture := fish.sprite_frames.get_frame_texture(fish.animation, fish.frame)
	if not texture:
		return
	pose_index = texture.get_meta(&"pose", 0)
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
		fish.position.y = -bottom - lift - flop_lift
		var pose: Transform2D = $FootPivot.transform * fish.transform
		pose.x *= mirror
		_update_collision(texture, pose)
		var left := INF
		var right := -INF
		for point: Vector2 in contour:
			var x := (pose * point).x
			left = minf(left, x)
			right = maxf(right, x)
		walk_wobble.shadow.position = shadow_offset + Vector2((left + right) * 0.5, 0)


func _deform_outline(contour: PackedVector2Array) -> PackedVector2Array:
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
			var steps := maxi(1, ceili(absf(points[i].x - points[i - 1].x) / 40.0)) if texture.get_meta(&"pose", 0) == 4 else 1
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
