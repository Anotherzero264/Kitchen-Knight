extends "res://enemy/slime.gd"

const MotionBounce = preload("res://combat/motion_bounce.gd")

@export_range(0.0, 1.0, 0.01) var dash_lock_threshold := 0.15
@export_range(100.0, 10000.0, 100.0) var dash_deceleration := 5000.0
@export_range(0.0, 1.0, 0.01) var dash_bounce_multiplier := 0.6

var dash_velocity := Vector2.ZERO
var dash_armed := true
var restart_dash_cycle := false
var current_dash_velocity := Vector2.ZERO


func _init() -> void:
	sound_prefix = "薄荷史莱姆"


func _physics_process(delta: float) -> void:
	current_dash_velocity = Vector2.ZERO
	super._physics_process(delta)
	if health <= 0 or current_dash_velocity.is_zero_approx():
		return

	var reflected_velocity := MotionBounce.reflect_after_slide(self, dash_velocity)
	if not reflected_velocity.is_equal_approx(dash_velocity):
		GameAudio.play_sound("薄荷碰撞反弹", "", 80)
		dash_velocity = reflected_velocity * dash_bounce_multiplier
		restart_dash_cycle = true


func _get_chase_velocity() -> Vector2:
	if restart_dash_cycle and dash_velocity.is_zero_approx():
		walk_wobble.progress = 0.001
		dash_armed = true
		restart_dash_cycle = false

	var curve := walk_wobble.jelly_curve
	var above_threshold := (
		curve != null and curve.sample(walk_wobble.progress) > dash_lock_threshold
	)

	if not above_threshold:
		dash_armed = true

	if not dash_velocity.is_zero_approx():
		# 减速同时作用于冲刺速度和减速度，让冲刺距离与速度同步下降。
		var slow := _dash_slow_factor()
		current_dash_velocity = dash_velocity * slow
		dash_velocity = dash_velocity.move_toward(
			Vector2.ZERO, dash_deceleration * slow * get_physics_process_delta_time()
		)
		return current_dash_velocity

	var chase_velocity := super._get_chase_velocity()
	if (
		not dash_armed
		or not above_threshold
		or not is_instance_valid(player)
		or knockback_left > 0.0
	):
		return chase_velocity

	GameAudio.play_sound("薄荷冲刺")
	dash_armed = false
	var direction := global_position.direction_to(player.global_position)
	var speed := move_speed * crawl_fast_multiplier
	dash_velocity = direction * speed
	current_dash_velocity = dash_velocity * _dash_slow_factor()
	return current_dash_velocity


func _dash_slow_factor() -> float:
	return clampf(1.0 - weapon_status.slow_fraction, 0.05, 1.0)


func recoil_after_hit(offset_to_target: Vector2) -> void:
	if not dash_velocity.is_zero_approx():
		var normal := -offset_to_target.normalized()
		if dash_velocity.dot(normal) < 0.0:
			dash_velocity = dash_velocity.bounce(normal) * dash_bounce_multiplier
		restart_dash_cycle = true
		return

	_restart_dash()
	super.recoil_after_hit(offset_to_target)


func _restart_dash() -> void:
	dash_velocity = Vector2.ZERO
	dash_armed = true
	restart_dash_cycle = true


func _set_knockback(impulse_velocity: Vector2) -> void:
	if health <= 0 or dash_velocity.is_zero_approx():
		super._set_knockback(impulse_velocity)
		return
	# The impulse redirects the dash for the rest of its motion.
	dash_velocity += impulse_velocity / get_weight()
