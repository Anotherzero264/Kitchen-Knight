extends "res://enemy/slime.gd"

# Align each centered attack frame to burrrger_01.png's bottom edge.
const BITE_FRAME_Y_OFFSETS := [-36.5, -27.5, -30.5, -29.5, -36.5]
const DEFAULT_BITE_CURVE := preload("res://enemy/burger_bite_curve.tres")
const AttackArea = preload("res://combat/attack_area.gd")
const FoodSlime = preload("res://enemy/slime.gd")

@export_range(1.0, 500.0, 1.0) var bite_range := 205.0
@export_range(0.0, 3.0, 0.01, "suffix:s") var bite_cooldown := 0.55
@export_range(1.0, 1500.0, 1.0) var food_detection_range := 520.0
@export var fed_move_speed := 320.0
@export var food_hit_effect: WeaponHit
@export_range(0.0, 30.0, 0.1, "suffix:s") var fed_speed_seconds := 5.0
@export_range(0.0, 1.0, 0.01) var fed_scale_bonus := 0.10
@export_range(0.05, 2.0, 0.01, "suffix:s") var growth_seconds := 0.32
@export_range(0.0, 100.0, 1.0) var move_speed_per_meal := 10.0
## 每完整吃掉一只史莱姆增加的重量。
@export_range(0.0, 3.0, 0.05) var weight_per_meal := 0.3

@onready var animated_sprite: AnimatedSprite2D = $FootPivot/AnimatedSprite2D
@onready var rest_sprite_offset: Vector2 = animated_sprite.offset
@onready var bite_area: AttackArea = $BiteArea
@onready var bite_offset_x: float = bite_area.position.x
@onready var base_scale: Vector2 = scale

var bite_cooldown_remaining := 0.0
var bite_pending := false
var food_target: FoodSlime
var fed_remaining := 0.0
var meals_eaten := 0
var growth_pending := false
var growth_tween: Tween


func _ready() -> void:
	sound_prefix = "汉堡"
	if walk_wobble.attack_curve == null:
		walk_wobble.attack_curve = DEFAULT_BITE_CURVE
		walk_wobble.attack_strength = 0.10

	animated_sprite.animation_finished.connect(_on_animation_finished)
	animated_sprite.frame_changed.connect(_update_frame_offset)
	animated_sprite.frame_changed.connect(_on_bite_frame_changed)
	animated_sprite.animation_changed.connect(_update_frame_offset)
	animated_sprite.play(&"idle")


func _physics_process(delta: float) -> void:
	bite_cooldown_remaining = maxf(0.0, bite_cooldown_remaining - delta)
	fed_remaining = maxf(0.0, fed_remaining - delta)
	walk_wobble.fed_walk_active = fed_remaining > 0.0
	if animated_sprite.animation != &"bite":
		food_target = _find_food(get_tree().get_nodes_in_group(&"burger_food"), food_detection_range)
	super._physics_process(delta)
	_scan_bite()


func _get_chase_velocity() -> Vector2:
	if animated_sprite.animation == &"bite" or growth_pending or growth_tween != null:
		return Vector2.ZERO

	var chase_velocity := super._get_chase_velocity()
	var target := _get_chase_target()
	var scaled_bite_range := bite_range * absf(global_scale.x)
	if (
		bite_cooldown_remaining <= 0.0
		and knockback_left <= 0.0
		and is_instance_valid(target)
		and global_position.distance_squared_to(target.global_position) <= scaled_bite_range * scaled_bite_range
	):
		walk_wobble.progress = 0.0
		animated_sprite.play(&"bite")
		walk_wobble.play_attack_with_offset(_get_bite_duration(), 0.0)
		return Vector2.ZERO

	return chase_velocity


func _get_chase_target() -> Node2D:
	# A bite can outlive its target. Validate before the typed call.
	if is_instance_valid(food_target) and _can_eat(food_target):
		return food_target
	food_target = null
	return super._get_chase_target()


func get_weight() -> float:
	return weight + meals_eaten * weight_per_meal


func _get_move_speed() -> float:
	var base_move_speed := fed_move_speed if fed_remaining > 0.0 else move_speed
	return base_move_speed + meals_eaten * move_speed_per_meal


func _can_eat(target: FoodSlime) -> bool:
	return (
		fed_remaining <= 0.0
		and not growth_pending
		and growth_tween == null
		and is_instance_valid(target)
		and not target.is_queued_for_deletion()
		and target.health > 0
		and target.is_in_group(&"burger_food")
		and (target.health * 10 <= target.max_health * 7 or health * 2 <= max_health)
	)


func _find_food(candidates: Array, radius: float = INF) -> FoodSlime:
	var closest: FoodSlime
	var closest_distance := radius * radius
	for candidate in candidates:
		if not is_instance_valid(candidate):
			continue
		var target := candidate as FoodSlime
		if not _can_eat(target):
			continue

		var distance := global_position.distance_squared_to(target.global_position)
		if distance <= closest_distance:
			closest = target
			closest_distance = distance

	return closest


func _get_bite_duration() -> float:
	var frames := animated_sprite.sprite_frames
	var duration := 0.0
	for frame_index in range(frames.get_frame_count(&"bite")):
		duration += frames.get_frame_duration(&"bite", frame_index)

	var frames_per_second := frames.get_animation_speed(&"bite") * absf(animated_sprite.speed_scale)
	return duration / maxf(frames_per_second, 0.001)


func _on_animation_finished() -> void:
	if animated_sprite.animation == &"bite":
		bite_cooldown_remaining = bite_cooldown
		animated_sprite.play(&"idle")
		if growth_pending:
			_start_growth()


func _on_bite_frame_changed() -> void:
	if animated_sprite.animation == &"bite" and animated_sprite.frame == 3:
		bite_pending = true


func _scan_bite() -> void:
	if not bite_pending:
		return

	bite_pending = false
	if health <= 0:
		return

	GameAudio.play_sound("汉堡咬合")
	bite_area.position.x = -bite_offset_x if animated_sprite.flip_h else bite_offset_x
	var food := _find_food(bite_area.get_targets_in_shape(&"burger_food"))
	if food != null:
		if food.take_burger_bite():
			GameAudio.play_sound("汉堡吞食")
			meals_eaten += 1
			growth_pending = true
			if animated_sprite.animation != &"bite":
				_start_growth()
		elif food_hit_effect != null:
			food.receive_weapon_status(food_hit_effect)
		return

	bite_area.begin_attack(self)
	bite_area.scan_hits()
	bite_area.end_attack()


func _start_growth() -> void:
	growth_pending = false
	var initial_scale := scale
	var grown_scale := base_scale * (1.0 + meals_eaten * fed_scale_bonus)
	var update_growth := func(phase: float) -> void:
		scale = initial_scale.lerp(grown_scale, smoothstep(0.0, 1.0, phase))
		walk_wobble.apply_growth(phase)

	growth_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	growth_tween.tween_method(update_growth, 0.0, 1.0, growth_seconds)
	growth_tween.finished.connect(_finish_growth)


func _finish_growth() -> void:
	growth_tween = null
	fed_remaining = fed_speed_seconds
	walk_wobble.fed_walk_active = fed_remaining > 0.0


func _play_death() -> void:
	growth_pending = false
	if growth_tween != null:
		growth_tween.kill()
		growth_tween = null

	animated_sprite.play(&"idle")
	super._play_death()


func _update_frame_offset() -> void:
	var offset := rest_sprite_offset
	if animated_sprite.animation == &"bite":
		var frame_index := animated_sprite.frame
		if frame_index < BITE_FRAME_Y_OFFSETS.size():
			offset.y += BITE_FRAME_Y_OFFSETS[frame_index]

	animated_sprite.offset = offset
