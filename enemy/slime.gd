extends CharacterBody2D

const WalkWobble = preload("res://player/walk_wobble.gd")
const WeaponStatus = preload("res://combat/weapon_status.gd")
const EnemySeparation = preload("res://enemy/enemy_separation.gd")

@export var move_speed: float = 140.0
@export var sprite_faces_left := false
@export_range(1, 100, 1) var max_health: int = 3
@export_range(1.0, 5000.0, 1.0) var knockback_deceleration: float = 1200.0
@export_range(0.0, 1.0, 0.05) var crawl_slow_multiplier := 0.65
@export_range(1.0, 3.0, 0.05) var crawl_fast_multiplier := 1.6
@export_range(1.0, 500.0, 1.0) var separation_radius := 240.0
@export_range(0.0, 3.0, 0.05) var separation_strength := 1.35
@export_range(0.0, 1500.0, 10.0) var hit_recoil_speed := 650.0
@export_range(1.0, 10000.0, 100.0) var hit_recoil_deceleration := 2600.0

@onready var player := get_tree().get_first_node_in_group(&"player") as Node2D
@onready var walk_wobble: WalkWobble = $WalkWobble
@onready var sprite: Node2D = walk_wobble.sprite
@onready var health: int = max_health

var knockback_velocity := Vector2.ZERO
var hit_recoil_velocity := Vector2.ZERO
var weapon_status := WeaponStatus.new()
var was_moving := false
var burger_bites := 0


func _physics_process(delta: float) -> void:
	var burn_damage := weapon_status.advance(delta)
	if burn_damage > 0:
		receive_weapon_hit(burn_damage, Vector2.ZERO)
		if health <= 0:
			return

	if hit_recoil_velocity.is_zero_approx():
		velocity = _get_chase_velocity() + knockback_velocity
	else:
		velocity = hit_recoil_velocity + knockback_velocity
		hit_recoil_velocity = hit_recoil_velocity.move_toward(
			Vector2.ZERO, hit_recoil_deceleration * delta
		)
	knockback_velocity = knockback_velocity.move_toward(
		Vector2.ZERO, knockback_deceleration * delta
	)
	move_and_slide()

	var actual_velocity := get_real_velocity()
	var moving := actual_velocity.length_squared() > 1.0
	if moving and not was_moving and is_zero_approx(walk_wobble.progress):
		walk_wobble.progress = randf()

	walk_wobble.update_motion(delta, moving)
	was_moving = moving
	_update_facing()


func _update_facing() -> void:
	var target := _get_chase_target()
	if is_instance_valid(target):
		var offset_x := target.global_position.x - global_position.x
		if absf(offset_x) > 2.0:
			sprite.set(&"flip_h", (offset_x < 0.0) != sprite_faces_left)


func _get_chase_velocity() -> Vector2:
	var target := _get_chase_target()
	if not is_instance_valid(target):
		return Vector2.ZERO

	var compression := 0.0
	if walk_wobble.jelly_curve != null:
		compression = clampf(
			walk_wobble.jelly_curve.sample(walk_wobble.progress), 0.0, 1.0
		)

	var speed_multiplier := lerpf(
		crawl_slow_multiplier, crawl_fast_multiplier, compression
	)
	var chase_direction := global_position.direction_to(target.global_position)
	var separation := EnemySeparation.get_push(self, separation_radius)
	var direction := (chase_direction + separation * separation_strength).limit_length(1.0)
	return direction * _get_move_speed() * speed_multiplier * (1.0 - weapon_status.slow_fraction)


func _get_chase_target() -> Node2D:
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group(&"player") as Node2D
	return player


func _get_move_speed() -> float:
	return move_speed


func recoil_after_hit(offset_to_target: Vector2) -> void:
	if health > 0:
		hit_recoil_velocity = -offset_to_target.normalized() * hit_recoil_speed


func take_burger_bite() -> bool:
	if health <= 0 or not is_in_group(&"burger_food"):
		return false

	burger_bites += 1
	if burger_bites < 2:
		walk_wobble.play_hurt()
		return false

	health = 0
	_play_death()
	return true


func receive_weapon_hit(damage: int, impulse_velocity: Vector2) -> void:
	if health <= 0:
		return

	health = maxi(0, health - maxi(0, damage))
	if health == 0:
		_play_death()
		return

	if not impulse_velocity.is_zero_approx():
		knockback_velocity = impulse_velocity
	if damage > 0:
		walk_wobble.play_hurt()


func receive_weapon_status(effect: WeaponHit) -> void:
	if health > 0:
		weapon_status.apply(effect)


func _play_death() -> void:
	set_physics_process(false)
	remove_from_group(&"enemy")
	set_deferred("collision_layer", 0)
	set_deferred("collision_mask", 0)

	var death_tween := walk_wobble.play_death()
	if death_tween != null:
		await death_tween.finished

	queue_free()
