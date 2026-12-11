extends CharacterBody2D

@export var move_speed: float = 300.0

@export_group("果冻效果")
@export var jelly_curve: Curve
@export var tilt_curve: Curve
@export_range(0.0, 15.0, 0.5) var tilt_degrees: float = 4.0
@export_range(0.1, 2.0, 0.01) var jelly_cycle_seconds: float = 0.35
@export_range(0.0, 0.35, 0.01) var jelly_strength: float = 0.20

@onready var foot_pivot: Node2D = $FootPivot
@onready var sprite: Sprite2D = $FootPivot/Sprite2D
@onready var rest_scale: Vector2 = sprite.scale
@onready var rest_position: Vector2 = sprite.position
@onready var knife: Node2D = $Knife
@onready var knife_rest_position: Vector2 = knife.position

var jelly_progress := 0.0


func _physics_process(delta: float) -> void:
	var direction := Input.get_vector(
		"move_left", "move_right", "move_up", "move_down"
	)
	velocity = direction * move_speed
	move_and_slide()

	var mouse_offset_x := get_global_mouse_position().x - global_position.x
	if absf(mouse_offset_x) > 2.0:
		sprite.flip_h = mouse_offset_x > 0.0

	_update_jelly(delta)
	_update_knife_bob()


func _update_jelly(delta: float) -> void:
	var moving := get_real_velocity().length_squared() > 1.0
	if moving or jelly_progress > 0.0:
		jelly_progress += delta / jelly_cycle_seconds
		if jelly_progress >= 1.0:
			jelly_progress = fposmod(jelly_progress, 1.0) if moving else 0.0

	if jelly_curve != null:
		var squash := jelly_curve.sample(jelly_progress) * jelly_strength
		var stretch := Vector2(1.0 + squash, 1.0 - squash)
		sprite.scale = rest_scale * stretch
		sprite.position = rest_position * stretch

	if tilt_curve != null:
		foot_pivot.rotation_degrees = tilt_curve.sample(jelly_progress) * tilt_degrees


func _update_knife_bob() -> void:
	# Jelly Curve compresses at progress 0.15 and 0.65.
	var half_cycle_progress := fposmod(jelly_progress, 0.5)
	var seconds_after_squash := (half_cycle_progress - 0.15) * jelly_cycle_seconds

	var delay_seconds := 0.03
	var bounce_seconds := 0.08
	var bounce_progress := clampf(
		(seconds_after_squash - delay_seconds) / bounce_seconds, 0.0, 1.0
	)

	var bounce := 1.0 - absf(2.0 * bounce_progress - 1.0)
	knife.position.y = knife_rest_position.y - bounce * 5.0
