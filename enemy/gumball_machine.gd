extends "res://enemy/slime.gd"

const Gumball = preload("res://combat/gumball.tscn")
const Bullet = preload("res://combat/bullet.gd")
const SHOT_FRAMES: Array[Texture2D] = [
	preload("res://asset/character/enemy/gumballmachine/gumballmachine_0002.png"),
	preload("res://asset/character/enemy/gumballmachine/gumballmachine_0003.png"),
	preload("res://asset/character/enemy/gumballmachine/gumballmachine_0004.png"),
	preload("res://asset/character/enemy/gumballmachine/gumballmachine_0005.png"),
]

@export_range(1.0, 1500.0, 1.0) var shooting_range := 800.0
@export_range(0.1, 10.0, 0.1, "suffix:s") var shot_interval := 1.5
@export var shot_hit_effect: WeaponHit

@onready var muzzle: Marker2D = $Marker2D
@onready var muzzle_offset_x := muzzle.position.x
@onready var shot_cooldown := shot_interval
@onready var body_sprite: Sprite2D = $FootPivot/Sprite2D
@onready var idle_texture := body_sprite.texture

var shot_tween: Tween


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if health <= 0:
		return

	muzzle.position.x = -muzzle_offset_x if sprite.get(&"flip_h") else muzzle_offset_x
	shot_cooldown = maxf(0.0, shot_cooldown - delta)
	var target := _get_chase_target()
	if shot_cooldown > 0.0 or _is_shooting():
		return
	if not is_instance_valid(target):
		return

	var offset := _get_shot_offset(target)
	if offset.is_zero_approx() or offset.length_squared() > shooting_range * shooting_range:
		return

	_play_shot_animation()


func _get_chase_velocity() -> Vector2:
	if _is_shooting():
		return Vector2.ZERO

	var target := _get_chase_target()
	if is_instance_valid(target) and _get_shot_offset(target).length_squared() <= shooting_range * shooting_range:
		return Vector2.ZERO

	return super._get_chase_velocity()


func _is_shooting() -> bool:
	return shot_tween != null and shot_tween.is_running()


func _update_facing() -> void:
	if not _is_shooting():
		super._update_facing()


func recoil_after_hit(_offset_to_target: Vector2) -> void:
	pass


func _fire_gumball() -> void:
	var target := _get_chase_target()
	if health <= 0 or not is_instance_valid(target):
		return

	var offset := _get_shot_offset(target)
	if offset.is_zero_approx():
		return

	var gumball := Gumball.instantiate() as Bullet
	get_parent().add_child(gumball)
	gumball.global_position = muzzle.global_position
	gumball.launch(self, offset, shot_hit_effect)
	shot_cooldown = shot_interval


func _get_shot_offset(target: Node2D) -> Vector2:
	var foot_pivot := target.get_node_or_null("FootPivot") as Node2D
	var aim_point := foot_pivot.global_position if foot_pivot != null else target.global_position
	return aim_point - muzzle.global_position


func _play_shot_animation() -> void:
	body_sprite.texture = SHOT_FRAMES[0]
	shot_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	shot_tween.tween_callback(body_sprite.set.bind(&"texture", SHOT_FRAMES[1])).set_delay(0.07)
	shot_tween.tween_callback(body_sprite.set.bind(&"texture", SHOT_FRAMES[2])).set_delay(0.06)
	shot_tween.tween_callback(_fire_gumball)
	shot_tween.tween_callback(body_sprite.set.bind(&"texture", SHOT_FRAMES[3])).set_delay(0.08)
	shot_tween.tween_callback(body_sprite.set.bind(&"texture", idle_texture)).set_delay(0.09)
