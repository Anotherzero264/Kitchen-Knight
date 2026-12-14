extends "res://enemy/slime.gd"

@export_range(0.0, 1.0, 0.01) var dash_lock_threshold := 0.15
@export_range(100.0, 10000.0, 100.0) var dash_deceleration := 5000.0

var dash_velocity := Vector2.ZERO
var dash_armed := true


func _get_chase_velocity() -> Vector2:
	var curve := walk_wobble.jelly_curve
	var above_threshold := (
		curve != null and curve.sample(walk_wobble.progress) > dash_lock_threshold
	)

	if not above_threshold:
		dash_armed = true

	if not dash_velocity.is_zero_approx():
		var current_velocity := dash_velocity
		dash_velocity = dash_velocity.move_toward(
			Vector2.ZERO, dash_deceleration * get_physics_process_delta_time()
		)
		return current_velocity

	var chase_velocity := super._get_chase_velocity()
	if (
		not dash_armed
		or not above_threshold
		or not is_instance_valid(player)
		or not knockback_velocity.is_zero_approx()
	):
		return chase_velocity

	dash_armed = false
	var direction := global_position.direction_to(player.global_position)
	var speed := move_speed * crawl_fast_multiplier * (1.0 - weapon_status.slow_fraction)
	dash_velocity = direction * speed
	return dash_velocity


func receive_weapon_hit(damage: int, impulse_velocity: Vector2) -> void:
	if health > 0 and not dash_velocity.is_zero_approx():
		dash_velocity += impulse_velocity
		super.receive_weapon_hit(damage, Vector2.ZERO)
		return

	super.receive_weapon_hit(damage, impulse_velocity)
