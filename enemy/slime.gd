extends CharacterBody2D

const WalkWobble = preload("res://player/walk_wobble.gd")
const WeaponStatus = preload("res://combat/weapon_status.gd")
const EnemySeparation = preload("res://enemy/enemy_separation.gd")
const BurnFlame = preload("res://combat/burn_flame.gd")
const MayoSlow = preload("res://combat/mayonnaise_slow.gd")
var mayo_slow: Node2D
const PepperParticles = preload("res://combat/hit_particles.gd")
var burn_flame: Node2D
var pepper_fx_cooldown := 0.0

@export var move_speed: float = 140.0
@export var sprite_faces_left := false
@export_range(1, 1000, 1) var max_health: int = 3
## 受击形变的最短触发间隔。连击仍逐次结算伤害和击退。
@export_range(0.0, 1.0, 0.01, "suffix:s") var hurt_animation_interval := 0.29
@export_group("Knockback")
## 重量越高，击退距离越短。
@export_range(0.1, 20.0, 0.05) var weight := 1.0
## 摩擦越大，停止越快。
@export_range(0.1, 5.0, 0.05) var friction := 1.0
## 基准冲击力对应重量和摩擦系数均为 1 时的基础距离和时间。
@export_range(1.0, 4000.0, 5.0) var reference_force := 1200.0
@export_range(0.0, 2000.0, 5.0, "suffix:px") var base_knockback_distance := 600.0
@export_range(0.05, 2.0, 0.01, "suffix:s") var base_knockback_seconds := 0.35
@export_group("")
@export_range(0.0, 1.0, 0.05) var crawl_slow_multiplier := 0.65
@export_range(1.0, 3.0, 0.05) var crawl_fast_multiplier := 1.6
@export_range(1.0, 500.0, 1.0) var separation_radius := 240.0
@export_range(0.0, 3.0, 0.05) var separation_strength := 1.35
@export_range(0.0, 1500.0, 10.0) var hit_recoil_speed := 650.0
@export_group("Burn Particles")
@export_range(1.0, 30.0, 0.5) var burn_particle_rate := 5.0
@export_range(0.2, 5.0, 0.05) var burn_particle_lifetime := 1.6
@export_range(5.0, 80.0, 1.0) var burn_particle_min_size := 16.0
@export_range(5.0, 100.0, 1.0) var burn_particle_max_size := 34.0
@export_range(0.0, 150.0, 1.0) var burn_particle_spread := 35.0
@export_range(0.0, 150.0, 1.0) var burn_particle_rise_speed := 38.0
@export_range(0.0, 100.0, 1.0) var burn_particle_head_gap := 22.0
@export_range(1.0, 3.0, 0.05) var burn_flash_scale := 1.45
@export_range(0.05, 0.6, 0.01) var burn_flash_seconds := 0.18
@export_group("Mayonnaise Slow")
@export var mayo_color := Color("#fff6d9")
@export_range(0.0, 1.0, 0.05) var mayo_opacity := 0.90
@export_range(10.0, 150.0, 1.0) var mayo_splash_radius := 40.0
@export_range(0.1, 1.5, 0.05) var mayo_fade_seconds := 0.35
@export_group("")
@export_range(1.0, 10000.0, 100.0) var hit_recoil_deceleration := 2600.0

@onready var player := get_tree().get_first_node_in_group(&"player") as Node2D
@onready var walk_wobble: WalkWobble = $WalkWobble
@onready var sprite: Node2D = walk_wobble.sprite
@onready var health: float = max_health

var knockback_left := 0.0
var hurt_animation_cooldown := 0.0
var lethal_knockback := false
var knockback_duration := 0.0
var knockback_offset := Vector2.ZERO
var hit_recoil_velocity := Vector2.ZERO
var weapon_status := WeaponStatus.new()
var was_moving := false
var burger_bites := 0
var pepper_slow := 0.0
var sound_prefix := "史莱姆"
var pepper_damage := 0.0


func expose_to_pepper(slow: float, damage: float) -> void:
	if damage > 0.0 and pepper_fx_cooldown <= 0.0:
		pepper_fx_cooldown = 0.55
		PepperParticles.spawn(self, global_position, Color("#a28c74"), 3, Vector2.UP)
	# Clouds run before enemies. Only the strongest exposure counts per tick.
	pepper_slow = maxf(pepper_slow, slow)
	pepper_damage = maxf(pepper_damage, damage)


func _physics_process(delta: float) -> void:
	pepper_fx_cooldown = maxf(0.0, pepper_fx_cooldown - delta)
	hurt_animation_cooldown = maxf(0.0, hurt_animation_cooldown - delta)
	var movement_factor := 1.0 - pepper_slow
	pepper_slow = 0.0
	if pepper_damage > 0.0:
		_damage_health(pepper_damage)
		pepper_damage = 0.0
		if is_zero_approx(health):
			health = 0.0
			_play_death()
			return

	var burn_damage := weapon_status.advance(delta)
	if burn_damage > 0:
		if is_instance_valid(burn_flame):
			burn_flame.flash()
		GameAudio.play_sound("敌人灼烧跳伤", "", 80)
		receive_weapon_hit(burn_damage, Vector2.ZERO)
		if health <= 0:
			return

	if knockback_left > 0.0:
		# Integrate a linearly decreasing speed, including the last partial tick.
		var step := minf(delta, knockback_left)
		var fraction := step * (2.0 * knockback_left - step) / (knockback_duration * knockback_duration)
		knockback_left = maxf(0.0, knockback_left - step)
		velocity = knockback_offset * fraction / delta
	elif hit_recoil_velocity.is_zero_approx():
		velocity = _get_chase_velocity() * movement_factor
	else:
		velocity = hit_recoil_velocity
		hit_recoil_velocity = hit_recoil_velocity.move_toward(
			Vector2.ZERO, hit_recoil_deceleration * delta
		)
	move_and_slide()
	if knockback_left > 0.0:
		for i in get_slide_collision_count():
			var collision := get_slide_collision(i)
			if collision.get_collider() is StaticBody2D and knockback_offset.dot(collision.get_normal()) < 0.0:
				knockback_left = 0.0
				break

	var actual_velocity := get_real_velocity()
	var moving := actual_velocity.length_squared() > 1.0
	if moving and not was_moving and is_zero_approx(walk_wobble.progress):
		walk_wobble.progress = randf()

	var previous_progress := walk_wobble.progress
	walk_wobble.update_motion(delta, moving)
	if moving and sound_prefix != "鱼" and walk_wobble.progress < previous_progress and knockback_left <= 0.0:
		GameAudio.play_sound(sound_prefix + "移动", "", 100)
	was_moving = moving
	_update_facing()


func _update_facing() -> void:
	var target := _get_chase_target()
	if is_instance_valid(target):
		var offset_x := target.global_position.x - global_position.x
		if absf(offset_x) > 2.0:
			var flipped := (offset_x < 0.0) != sprite_faces_left
			sprite.set(&"flip_h", flipped)
			var shadow := walk_wobble.shadow
			if shadow and shadow.flip_h != flipped:
				shadow.flip_h = flipped
				# Sprite flipping uses the artwork's local origin, which can be off-center.
				var pivot_x := walk_wobble.foot_pivot.position.x + walk_wobble.rest_position.x
				shadow.position.x = 2.0 * pivot_x - shadow.position.x
				shadow.offset.x = -shadow.offset.x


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
		_play_hit_reaction()
		return false

	health = 0
	_play_death()
	return true


func get_weight() -> float:
	return weight


func receive_weapon_hit(damage: float, impulse_velocity: Vector2) -> void:
	if health <= 0:
		return

	_damage_health(maxf(0.0, damage))
	if not impulse_velocity.is_zero_approx() and base_knockback_distance > 0.0:
		_set_knockback(impulse_velocity)
		lethal_knockback = health == 0
	if health == 0:
		_play_death()
		return

	if damage > 0:
		_play_hit_reaction()


func _play_hit_reaction() -> void:
	if hurt_animation_cooldown > 0.0:
		return
	walk_wobble.play_hurt()
	GameAudio.play_sound(sound_prefix + "受击", "敌人受击", 40)
	hurt_animation_cooldown = maxf(walk_wobble.hurt_seconds, hurt_animation_interval)


func _damage_health(amount: float) -> void:
	health = maxf(0.0, health - amount)


func _set_knockback(impulse_velocity: Vector2) -> void:
	var strength := impulse_velocity.length() / reference_force
	knockback_offset = impulse_velocity.normalized() * base_knockback_distance * strength / get_weight()
	knockback_duration = base_knockback_seconds * sqrt(minf(strength, 1.0)) / friction
	knockback_left = knockback_duration
	hit_recoil_velocity = Vector2.ZERO


func receive_weapon_status(effect: WeaponHit) -> void:
	if health > 0:
		if effect.burn_damage_per_second > 0 and effect.burn_seconds > 0.0 and weapon_status.burn_remaining <= 0.0:
			GameAudio.play_sound("敌人着火", "", 60)
		if effect.slow_fraction > 0.0 and effect.slow_seconds > 0.0 and weapon_status.slow_remaining <= 0.0:
			GameAudio.play_sound("敌人被减速", "", 60)
		weapon_status.apply(effect)
		if weapon_status.burn_remaining > 0.0 and not is_instance_valid(burn_flame):
			burn_flame = BurnFlame.new()
			burn_flame.enemy = self
			add_child(burn_flame)


func add_mayonnaise_splash(point: Vector2) -> void:
	if health <= 0 or weapon_status.slow_remaining <= 0.0:
		return
	if not is_instance_valid(mayo_slow):
		mayo_slow = MayoSlow.new()
		mayo_slow.enemy = self
		sprite.add_child(mayo_slow)
	mayo_slow.add_splash(point)


func _play_death() -> void:
	GameAudio.play_sound(sound_prefix + "死亡", "敌人死亡")
	set_physics_process(false)
	remove_from_group(&"enemy")
	set_deferred("collision_layer", 0)
	set_deferred("collision_mask", 2 if lethal_knockback else 0)

	var death_tween := walk_wobble.play_death()
	if lethal_knockback:
		if death_tween == null:
			death_tween = create_tween()
			death_tween.tween_property(self, "modulate:a", 0.0, knockback_duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		death_tween.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
		var slide := death_tween.parallel().tween_method(_slide_on_death, position, position + knockback_offset, knockback_duration)
		slide.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if death_tween != null:
		await death_tween.finished

	queue_free()


func _slide_on_death(target_position: Vector2) -> void:
	if lethal_knockback and move_and_collide(target_position - position):
		lethal_knockback = false
