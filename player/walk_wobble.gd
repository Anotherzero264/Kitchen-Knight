extends Node

enum Compression { WALK, FED_WALK, ATTACK, HURT }

const MAX_WALK_SQUASH := 0.60

@export_group("走路压缩")
@export var foot_pivot: Node2D
@export var sprite: Node2D
@export var jelly_curve: Curve
@export var tilt_curve: Curve
@export_range(0.0, 15.0, 0.5) var tilt_degrees := 3.0
@export_range(0.1, 2.0, 0.01) var jelly_cycle_seconds := 0.36
@export_range(0.0, MAX_WALK_SQUASH, 0.01) var jelly_strength := 0.10

@export_group("进食后走路压缩")
@export var fed_jelly_curve: Curve
@export_range(0.1, 2.0, 0.01, "suffix:s") var fed_jelly_cycle_seconds := 0.45
@export_range(0.0, MAX_WALK_SQUASH, 0.01) var fed_jelly_strength := 0.4

@export_group("进食长大形变")
@export var growth_curve: Curve
@export_range(0.0, 0.4, 0.01) var growth_strength := 0.14

@export_group("攻击压缩")
@export var attack_curve: Curve
@export_range(0.0, 0.35, 0.01) var attack_strength := 0.14
@export_range(-0.15, 0.15, 0.005, "suffix:s") var attack_time_offset := 0.0

@export_group("受伤压缩")
@export var hurt_curve: Curve
@export_range(0.05, 1.0, 0.01) var hurt_seconds := 0.24
@export_range(0.0, 0.35, 0.01) var hurt_strength := 0.22

@export_group("死亡压缩")
@export var death_compression_enabled := false
@export var death_curve: Curve
@export_range(0.05, 2.0, 0.01, "suffix:s") var death_seconds := 0.22
@export_range(0.0, 0.95, 0.01) var death_strength := 0.88
@export_range(0.0, 1.0, 0.01) var death_width_gain := 0.40
@export_range(0.0, 0.99, 0.01) var death_fade_start := 0.36

@onready var rest_scale: Vector2 = sprite.scale
@onready var rest_position: Vector2 = sprite.position
@onready var rest_rotation: float = foot_pivot.rotation_degrees
@onready var rest_pivot_scale: Vector2 = foot_pivot.scale
@onready var shadow := get_node_or_null("../GroundShadow") as Sprite2D
@onready var shadow_rest_scale := shadow.scale if shadow else Vector2.ONE

var progress := 0.0
var fed_walk_active := false
var attack_remaining := 0.0
var attack_duration := 0.0
var hurt_remaining := 0.0
var compression := Compression.WALK
var current_squash := 0.0
var transition_offset := 0.0


func update_motion(delta: float, moving: bool) -> void:
	var cycle_seconds := fed_jelly_cycle_seconds if fed_walk_active else jelly_cycle_seconds
	if moving or progress > 0.0:
		progress += delta / cycle_seconds
		if progress >= 1.0:
			progress = fposmod(progress, 1.0) if moving else 0.0

	if moving:
		attack_remaining = 0.0

	var target := 0.0
	var next_compression := Compression.WALK
	if hurt_remaining > 0.0 and hurt_curve != null:
		next_compression = Compression.HURT
		target = hurt_curve.sample(1.0 - hurt_remaining / hurt_seconds) * hurt_strength
	elif attack_remaining > 0.0 and attack_curve != null:
		next_compression = Compression.ATTACK
		var phase := clampf(1.0 - attack_remaining / attack_duration, 0.0, 1.0)
		target = attack_curve.sample(phase) * attack_strength
	elif fed_walk_active and fed_jelly_curve != null:
		next_compression = Compression.FED_WALK
		target = fed_jelly_curve.sample(progress) * fed_jelly_strength
	elif jelly_curve != null:
		target = jelly_curve.sample(progress) * jelly_strength

	attack_remaining = maxf(0.0, attack_remaining - delta)
	hurt_remaining = maxf(0.0, hurt_remaining - delta)

	if next_compression != compression:
		transition_offset = current_squash - target
		compression = next_compression
	transition_offset *= exp(-60.0 * delta)
	var walking := compression == Compression.WALK or compression == Compression.FED_WALK
	var squash_limit := MAX_WALK_SQUASH if walking else 0.35
	current_squash = clampf(target + transition_offset, -squash_limit, squash_limit)
	var stretch := Vector2(1.0 + current_squash, 1.0 - current_squash)
	sprite.scale = rest_scale * stretch
	sprite.position = rest_position * stretch

	if tilt_curve != null:
		foot_pivot.rotation_degrees = rest_rotation + tilt_curve.sample(progress) * tilt_degrees
	_update_shadow()


func _update_shadow() -> void:
	if shadow == null:
		return
	# Track the footprint while keeping the shadow flat on the floor.
	var width := (sprite.scale.x / rest_scale.x) * (foot_pivot.scale.x / rest_pivot_scale.x)
	shadow.scale = shadow_rest_scale * Vector2(width, lerpf(1.0, width, 0.45))


func apply_growth(phase: float) -> void:
	var squash := 0.0
	if growth_curve != null and phase < 1.0:
		squash = clampf(growth_curve.sample(phase), -1.0, 1.0) * growth_strength
	foot_pivot.scale = rest_pivot_scale * Vector2(1.0 + squash, 1.0 - squash)
	_update_shadow()


func play_attack(duration: float) -> void:
	play_attack_with_offset(duration, attack_time_offset)


func play_attack_with_offset(duration: float, time_offset: float) -> void:
	attack_duration = maxf(duration, 0.001)
	attack_remaining = maxf(0.0, attack_duration + time_offset)


func play_hurt() -> void:
	hurt_remaining = hurt_seconds


func play_death() -> Tween:
	if not death_compression_enabled:
		return null

	var base_scale := foot_pivot.scale
	var start_rotation := foot_pivot.rotation_degrees
	var start_alpha := sprite.self_modulate.a

	var update_death := func(phase: float) -> void:
		var squash := phase if death_curve == null else clampf(death_curve.sample(phase), -1.0, 1.0)
		foot_pivot.scale = base_scale * Vector2(
			1.0 + squash * death_width_gain, 1.0 - squash * death_strength
		)
		foot_pivot.rotation_degrees = lerpf(start_rotation, rest_rotation, smoothstep(0.0, 0.36, phase))
		var fade := clampf(inverse_lerp(death_fade_start, 1.0, phase), 0.0, 1.0)
		sprite.self_modulate.a = start_alpha * (1.0 - fade)
		_update_shadow()
		if shadow:
			shadow.self_modulate.a = 1.0 - fade

	var tween := create_tween()
	tween.tween_method(update_death, 0.0, 1.0, death_seconds)
	return tween
