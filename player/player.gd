extends CharacterBody2D

@export var move_speed: float = 300.0
@export var max_health: int = 5
@export var hurt_invulnerability_seconds: float = 0.5
@export_range(1.0, 8000.0, 1.0) var knockback_deceleration := 4200.0
@export_range(0.0, 2000.0, 10.0) var minimum_hurt_knockback_speed := 1000.0
@export var hurt_texture: Texture2D = preload("res://asset/character/major/main_02.png")

const WalkWobble = preload("res://player/walk_wobble.gd")
const WeaponStatus = preload("res://combat/weapon_status.gd")
const Knife = preload("res://player/knife.gd")
const KNIFE_SCENE := preload("res://weapon/knife.tscn")
const GUN_SCENES: Array[PackedScene] = [
	preload("res://weapon/gun.tscn"),
	preload("res://weapon/mustard_gun.tscn"),
	preload("res://weapon/mayonnaise_gun.tscn"),
]

@onready var walk_wobble: WalkWobble = $WalkWobble
@onready var sprite: Sprite2D = $FootPivot/Sprite2D
@onready var rest_texture: Texture2D = sprite.texture
@onready var body_collision: CollisionShape2D = $CollisionShape2D
@onready var health: int = max_health
@onready var weapon_point: Marker2D = $weapon_point
@onready var knife: Knife = get_node_or_null("Knife") as Knife
@onready var knife_rest_position: Vector2 = knife.position if knife != null else Vector2.ZERO

var gun: Node2D
var gun_index := 0
var hurt_invulnerability_remaining := 0.0
var enemy_collision_exceptions: Array[PhysicsBody2D] = []
var knockback_velocity := Vector2.ZERO
var weapon_status := WeaponStatus.new()


func _ready() -> void:
	if knife != null:
		knife.swing_started.connect(walk_wobble.play_attack)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo():
		return

	if event.is_action_pressed(&"equip_knife"):
		_equip_knife()
	elif event.is_action_pressed(&"equip_ketchup_gun"):
		_equip_gun()
	else:
		return

	get_viewport().set_input_as_handled()


func _equip_knife() -> void:
	if is_instance_valid(knife):
		return

	if is_instance_valid(gun):
		remove_child(gun)
		gun.queue_free()
		gun = null

	knife = KNIFE_SCENE.instantiate() as Knife
	knife.position = weapon_point.position
	knife_rest_position = knife.position
	knife.swing_started.connect(walk_wobble.play_attack)
	add_child(knife)


func _equip_gun() -> void:
	if is_instance_valid(gun):
		remove_child(gun)
		gun.queue_free()
		gun_index = (gun_index + 1) % GUN_SCENES.size()
	else:
		gun_index = 0

	if is_instance_valid(knife):
		remove_child(knife)
		knife.queue_free()
		knife = null

	gun = GUN_SCENES[gun_index].instantiate() as Node2D
	gun.position = weapon_point.position
	gun.connect(&"shot_fired", walk_wobble.play_attack_with_offset)
	add_child(gun)


func _physics_process(delta: float) -> void:
	weapon_status.advance(delta)
	if hurt_invulnerability_remaining > 0.0:
		hurt_invulnerability_remaining = maxf(0.0, hurt_invulnerability_remaining - delta)
		_ignore_enemy_collisions()
	if knockback_velocity.is_zero_approx():
		var direction := Input.get_vector(
			"move_left", "move_right", "move_up", "move_down"
		)
		velocity = direction * move_speed * (1.0 - weapon_status.slow_fraction)
	else:
		velocity = knockback_velocity
		knockback_velocity = knockback_velocity.move_toward(Vector2.ZERO, knockback_deceleration * delta)

	move_and_slide()
	_try_restore_body_collision()

	var mouse_offset_x := get_global_mouse_position().x - global_position.x
	if absf(mouse_offset_x) > 2.0:
		sprite.flip_h = mouse_offset_x > 0.0

	walk_wobble.update_motion(delta, get_real_velocity().length_squared() > 1.0)
	if walk_wobble.hurt_remaining <= 0.0 and sprite.texture == hurt_texture:
		sprite.texture = rest_texture
	_update_knife_bob()


func receive_weapon_hit(damage: int, impulse_velocity: Vector2) -> bool:
	if damage <= 0 or health <= 0 or hurt_invulnerability_remaining > 0.0:
		return false

	health = maxi(0, health - damage)
	hurt_invulnerability_remaining = hurt_invulnerability_seconds
	if hurt_invulnerability_remaining > 0.0:
		_ignore_enemy_collisions.call_deferred()
	knockback_velocity = impulse_velocity
	if not impulse_velocity.is_zero_approx():
		knockback_velocity = impulse_velocity.normalized() * maxf(
			minimum_hurt_knockback_speed, impulse_velocity.length() * 1.35
		)
	walk_wobble.play_hurt()

	if hurt_texture != null:
		sprite.texture = hurt_texture
	return true


func _ignore_enemy_collisions() -> void:
	for node in get_tree().get_nodes_in_group(&"enemy"):
		var enemy := node as PhysicsBody2D
		if enemy == null or enemy in enemy_collision_exceptions:
			continue
		add_collision_exception_with(enemy)
		enemy.add_collision_exception_with(self)
		enemy_collision_exceptions.append(enemy)


func _try_restore_body_collision() -> void:
	if enemy_collision_exceptions.is_empty() or hurt_invulnerability_remaining > 0.0:
		return

	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = body_collision.shape
	query.transform = body_collision.global_transform
	query.margin = 12.0
	query.collision_mask = collision_mask
	query.exclude = [get_rid()]
	var overlaps := get_world_2d().direct_space_state.intersect_shape(query, 256)
	var overlapping_bodies: Array[Object] = []
	for result in overlaps:
		overlapping_bodies.append(result["collider"])

	for enemy in enemy_collision_exceptions.duplicate():
		if not is_instance_valid(enemy):
			enemy_collision_exceptions.erase(enemy)
		elif enemy not in overlapping_bodies:
			remove_collision_exception_with(enemy)
			enemy.remove_collision_exception_with(self)
			enemy_collision_exceptions.erase(enemy)


func receive_weapon_status(effect: WeaponHit) -> void:
	if health > 0:
		weapon_status.apply_slow(effect)


func _update_knife_bob() -> void:
	if not is_instance_valid(knife):
		return

	# Jelly Curve compresses at progress 0.15 and 0.65.
	var half_cycle_progress := fposmod(walk_wobble.progress, 0.5)
	var seconds_after_squash := (half_cycle_progress - 0.15) * walk_wobble.jelly_cycle_seconds

	var delay_seconds := 0.03
	var bounce_seconds := 0.08
	var bounce_progress := clampf(
		(seconds_after_squash - delay_seconds) / bounce_seconds, 0.0, 1.0
	)

	var bounce := 1.0 - absf(2.0 * bounce_progress - 1.0)
	knife.position.y = knife_rest_position.y - bounce * 5.0
