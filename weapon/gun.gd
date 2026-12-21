extends Node2D

signal shot_fired(duration: float, body_attack_offset: float)

const Bullet = preload("res://combat/bullet.gd")
const BULLET_SCENE := preload("res://combat/bullet.tscn")

@export_range(0.05, 5.0, 0.01) var shot_interval := 0.25
@export_range(-0.15, 0.15, 0.001, "suffix:s") var body_attack_offset := 0.0
@export var hit_effect: WeaponHit
@export var bullet_texture: Texture2D = preload("res://asset/weapon/saucebullet_01.png")
@export_range(0.01, 0.99, 0.01) var squeeze_display_ratio := 0.32
@export var squeezed_texture: Texture2D = preload("res://asset/weapon/sauce_01_hand.png")
@export var squeeze_curve: Curve
@export_range(0.0, 0.4, 0.01) var squeeze_strength := 0.18

@onready var muzzle: Marker2D = $Marker2D
@onready var bottle_sprite: Sprite2D = $Sprite2D
@onready var rest_texture: Texture2D = bottle_sprite.texture
@onready var bottle_rest_scale: Vector2 = bottle_sprite.scale

var cooldown := 0.0
var active_shot_interval := 0.0
var active_display_ratio := 0.32


func _process(delta: float) -> void:
	cooldown = maxf(0.0, cooldown - delta)
	_update_squeeze_motion()
	_aim_at_mouse()
	if cooldown <= 0.0 and Input.is_action_pressed(&"shoot"):
		_fire()


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"shoot") or cooldown > 0.0:
		return

	_fire()
	get_viewport().set_input_as_handled()


func _fire() -> void:
	_aim_at_mouse()
	cooldown = maxf(shot_interval, 0.001)
	_emit_projectile()
	active_shot_interval = cooldown
	active_display_ratio = clampf(squeeze_display_ratio, 0.01, 0.99)
	_update_squeeze_motion()
	shot_fired.emit(active_shot_interval, body_attack_offset)


func _emit_projectile() -> void:
	var instance := BULLET_SCENE.instantiate()
	var bullet := instance as Bullet
	if bullet == null:
		push_error("bullet.tscn root must use res://combat/bullet.gd.")
		if instance != null:
			instance.free()
		return

	get_tree().current_scene.add_child(bullet)
	bullet.global_position = muzzle.global_position
	bullet.launch(get_parent() as Node2D, -global_transform.y.normalized(), hit_effect, bullet_texture)


func _aim_at_mouse() -> void:
	var offset := get_global_mouse_position() - global_position
	if offset.length_squared() > 2.0:
		# The bottle points up in the gun scene.
		global_rotation = offset.angle() + PI / 2.0


func _update_squeeze_motion() -> void:
	if active_shot_interval <= 0.0:
		return

	if cooldown <= 0.0:
		bottle_sprite.texture = rest_texture
		bottle_sprite.scale = bottle_rest_scale
		active_shot_interval = 0.0
		return

	var progress := 1.0 - cooldown / active_shot_interval
	var showing_squeezed := progress < active_display_ratio
	bottle_sprite.texture = squeezed_texture if showing_squeezed and squeezed_texture != null else rest_texture
	if squeeze_curve == null:
		return

	var phase: float
	if showing_squeezed:
		phase = lerpf(0.0, 0.5, progress / active_display_ratio)
	else:
		phase = lerpf(0.5, 1.0, inverse_lerp(active_display_ratio, 1.0, progress))

	var squash := clampf(squeeze_curve.sample(phase), -1.0, 1.0) * squeeze_strength
	bottle_sprite.scale = bottle_rest_scale * Vector2(1.0 + squash, 1.0 - squash)
