extends CharacterBody2D

@export var move_speed: float = 300.0
@export var max_health: int = 5
@export var hurt_invulnerability_seconds: float = 0.5
@export_range(1.0, 5000.0, 1.0) var knockback_deceleration := 1400.0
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
		if hurt_invulnerability_remaining <= 0.0:
			body_collision.set_deferred(&"disabled", false)
	if knockback_velocity.is_zero_approx():
		var direction := Input.get_vector(
			"move_left", "move_right", "move_up", "move_down"
		)
		velocity = direction * move_speed * (1.0 - weapon_status.slow_fraction)
	else:
		velocity = knockback_velocity
		knockback_velocity = knockback_velocity.move_toward(Vector2.ZERO, knockback_deceleration * delta)

	move_and_slide()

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
		body_collision.set_deferred(&"disabled", true)
	knockback_velocity = impulse_velocity
	walk_wobble.play_hurt()

	if hurt_texture != null:
		sprite.texture = hurt_texture
	return true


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
