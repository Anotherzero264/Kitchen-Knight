extends Node2D

signal swing_started(duration: float)

const TRAIL_SEGMENTS := 24
const AttackArea = preload("res://combat/attack_area.gd")

@export_range(0.08, 0.5, 0.01) var swing_seconds := 0.18
@export_range(0.0, 1.0, 0.01) var recovery_seconds := 0.14
@export_range(0.0, 0.12, 0.005, "suffix:s") var hitstop_seconds := 0.045
@export_range(30.0, 180.0, 1.0) var swing_degrees := 110.0
@export_range(1.0, 250.0, 1.0) var trail_radius := 137.0
@export_range(1.0, 500.0, 1.0) var trail_width := 34.0
@export var trail_outer_color := Color(1.0, 0.91, 0.68, 1.0)
@export var trail_inner_color := Color(1.0, 0.68, 0.30, 0.25)

@onready var grip: Node2D = $Grip
@onready var knife_sprite: Sprite2D = $Grip/KnifeSprite
@onready var hitbox: AttackArea = $Grip/Area2D
@onready var hitbox_rest_position: Vector2 = hitbox.position
@onready var hitbox_rest_rotation: float = hitbox.rotation

var aim_angle := PI
var facing_side := -1.0
var swing_angle := PI
var swing_side := -1.0
var swing_remaining := 0.0
var recovery_remaining := 0.0
var hitstop_remaining := 0.0
var has_hitstop_this_swing := false


func _ready() -> void:
	hitbox.enemy_hit.connect(_on_enemy_hit)


func _on_enemy_hit(_enemy: Node2D, _offset: Vector2) -> void:
	if swing_remaining <= 0.0 or has_hitstop_this_swing:
		return

	has_hitstop_this_swing = true
	hitstop_remaining = hitstop_seconds


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("shoot") and swing_remaining <= 0.0 and recovery_remaining <= 0.0:
		_start_swing()
		get_viewport().set_input_as_handled()


func _start_swing() -> void:
	has_hitstop_this_swing = false
	hitstop_remaining = 0.0
	_update_aim()
	swing_angle = aim_angle
	swing_side = facing_side
	_set_knife_flipped(swing_side > 0.0)
	swing_remaining = swing_seconds
	grip.rotation = swing_angle - deg_to_rad(swing_degrees) * 0.5 * swing_side
	hitbox.begin_attack(get_parent() as Node2D)
	swing_started.emit(swing_seconds)


func _process(delta: float) -> void:
	if hitstop_remaining > 0.0:
		var paused_time := minf(delta, hitstop_remaining)
		hitstop_remaining -= paused_time
		delta -= paused_time
		if delta <= 0.0:
			return

	if swing_remaining > 0.0:
		swing_remaining = maxf(0.0, swing_remaining - delta)
		var progress := 1.0 - swing_remaining / swing_seconds
		var half_arc := deg_to_rad(swing_degrees) * 0.5
		var sweep := lerpf(-half_arc, half_arc, smoothstep(0.0, 1.0, progress))
		grip.rotation = swing_angle + sweep * swing_side
		if swing_remaining <= 0.0:
			recovery_remaining = recovery_seconds
			hitbox.end_attack()
	else:
		recovery_remaining = maxf(0.0, recovery_remaining - delta)
		if recovery_remaining <= 0.0 and Input.is_action_pressed("shoot"):
			_start_swing()
		else:
			_update_aim()
			if recovery_remaining > 0.0:
				var end_angle := swing_angle + deg_to_rad(swing_degrees) * 0.5 * swing_side
				var progress := 1.0 - recovery_remaining / recovery_seconds
				grip.rotation = lerp_angle(
					end_angle, aim_angle, smoothstep(0.0, 1.0, progress)
				)
			else:
				grip.rotation = aim_angle
				_set_knife_flipped(facing_side > 0.0)

	queue_redraw()


func _set_knife_flipped(flipped: bool) -> void:
	knife_sprite.flip_h = flipped
	var offset_y := hitbox_rest_position.y - knife_sprite.position.y
	hitbox.position.y = knife_sprite.position.y + (-offset_y if flipped else offset_y)
	hitbox.rotation = -hitbox_rest_rotation if flipped else hitbox_rest_rotation


func _update_aim() -> void:
	var offset := get_local_mouse_position()
	if absf(offset.x) > 2.0:
		facing_side = 1.0 if offset.x > 0.0 else -1.0
	if offset.length_squared() > 4.0:
		aim_angle = offset.angle()


func _draw() -> void:
	if swing_remaining <= 0.0:
		return

	var progress := 1.0 - swing_remaining / swing_seconds
	var half_arc := deg_to_rad(swing_degrees) * 0.5
	var start_angle := swing_angle - half_arc * swing_side
	var end_angle := grip.rotation
	if absf(end_angle - start_angle) < 0.001:
		return

	var width := lerpf(minf(trail_width, trail_radius * 0.95), 0.75,
		smoothstep(0.35, 0.95, progress))
	var opacity := 1.0 - smoothstep(0.85, 1.0, progress)
	var points := PackedVector2Array()
	var colors := PackedColorArray()

	for index in range(TRAIL_SEGMENTS + 1):
		var along := float(index) / TRAIL_SEGMENTS
		var direction := Vector2.from_angle(lerpf(start_angle, end_angle, along))
		points.append(direction * trail_radius)
		colors.append(Color(trail_outer_color, trail_outer_color.a * opacity * along))

	for index in range(TRAIL_SEGMENTS, -1, -1):
		var along := float(index) / TRAIL_SEGMENTS
		var direction := Vector2.from_angle(lerpf(start_angle, end_angle, along))
		var local_width := lerpf(0.5, width, along)
		points.append(direction * (trail_radius - local_width))
		colors.append(Color(trail_inner_color, trail_inner_color.a * opacity * along))

	draw_polygon(points, colors)
