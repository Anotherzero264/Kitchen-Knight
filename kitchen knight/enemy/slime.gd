extends CharacterBody2D

const WalkWobble = preload("res://player/walk_wobble.gd")
const WeaponStatus = preload("res://combat/weapon_status.gd")
const EnemySeparation = preload("res://enemy/enemy_separation.gd")

@export var move_speed: float = 140.0
@export_range(1, 100, 1) var max_health: int = 3
@export_range(1.0, 5000.0, 1.0) var knockback_deceleration: float = 1200.0
@export_range(0.0, 1.0, 0.05) var crawl_slow_multiplier := 0.65
@export_range(1.0, 3.0, 0.05) var crawl_fast_multiplier := 1.6
@export_range(1.0, 500.0, 1.0) var separation_radius := 240.0
@export_range(0.0, 3.0, 0.05) var separation_strength := 1.35

@onready var player := get_tree().get_first_node_in_group(&"player") as Node2D
@onready var sprite: Sprite2D = $FootPivot/Sprite2D
@onready var walk_wobble: WalkWobble = $WalkWobble
@onready var health: int = max_health

var knockback_velocity := Vector2.ZERO
var knockback_initial_speed := 0.0
var weapon_status := WeaponStatus.new()
var was_moving := false


func _physics_process(delta: float) -> void:
	var burn_damage := weapon_status.advance(delta)
	if burn_damage > 0:
		receive_weapon_hit(burn_damage, Vector2.ZERO)
		if health <= 0:
			return

	var chase_velocity := _get_chase_velocity()
	velocity = chase_velocity

	if not knockback_velocity.is_zero_approx():
		var recovery := 1.0 - knockback_velocity.length() / knockback_initial_speed
		var chase_weight := smoothstep(0.5, 1.0, recovery)
		velocity = knockback_velocity.lerp(chase_velocity, chase_weight)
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
	if is_instance_valid(player):
		var offset_x := player.global_position.x - global_position.x
		if absf(offset_x) > 2.0:
			sprite.flip_h = offset_x < 0.0


func _get_chase_velocity() -> Vector2:
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group(&"player") as Node2D
		if player == null:
			return Vector2.ZERO

	var compression := 0.0
	if walk_wobble.jelly_curve != null:
		compression = clampf(
			walk_wobble.jelly_curve.sample(walk_wobble.progress), 0.0, 1.0
		)

	var speed_multiplier := lerpf(
		crawl_slow_multiplier, crawl_fast_multiplier, compression
	)
	var chase_direction := global_position.direction_to(player.global_position)
	var separation := EnemySeparation.get_push(self, separation_radius)
	var direction := (chase_direction + separation * separation_strength).limit_length(1.0)
	return direction * move_speed * speed_multiplier * (1.0 - weapon_status.slow_fraction)


func receive_weapon_hit(damage: int, impulse_velocity: Vector2) -> void:
	if health <= 0:
		return

	health = maxi(0, health - maxi(0, damage))
	if health == 0:
		_play_death()
		return

	if not impulse_velocity.is_zero_approx():
		knockback_velocity = impulse_velocity
		knockback_initial_speed = impulse_velocity.length()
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
