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
## 子弹外观与碰撞体的统一缩放倍率。
@export_range(0.25, 5.0, 0.05) var bullet_scale := 1.0
@export_range(0.0, 1440.0, 15.0, "suffix:°/s") var bullet_spin_speed := 420.0
@export var bullet_textures: Array[Texture2D] = [
	preload("res://asset/character/enemy/gumballmachine/gumball_bullet_00.png"),
	preload("res://asset/character/enemy/gumballmachine/gumball_bullet_01.png"),
	preload("res://asset/character/enemy/gumballmachine/gumball_bullet_02.png"),
]

@export_group("Wander")
@export_range(0.0, 1.5, 0.05) var wander_speed_ratio := 0.6
@export_range(0.1, 3.0, 0.05, "suffix:s") var wander_interval := 0.9

@onready var muzzle: Marker2D = $Marker2D
@onready var muzzle_offset_x := muzzle.position.x
@onready var shot_cooldown := shot_interval
@onready var body_sprite: Sprite2D = $FootPivot/Sprite2D
@onready var idle_texture := body_sprite.texture

var shot_tween: Tween
var wander_direction := Vector2.ZERO
var wander_left := 0.0


func _init() -> void:
	sound_prefix = "泡泡糖机"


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
	if not is_instance_valid(target) or _get_shot_offset(target).length() > shooting_range:
		wander_left = 0.0
		return super._get_chase_velocity()

	wander_left -= get_physics_process_delta_time()
	if wander_left <= 0.0:
		wander_left = wander_interval * randf_range(0.75, 1.25)
		wander_direction = Vector2.from_angle(randf_range(0.0, TAU))
	for i in get_slide_collision_count():
		var normal := get_slide_collision(i).get_normal()
		if wander_direction.dot(normal) < 0.0:
			wander_direction = wander_direction.bounce(normal)
	var speed := move_speed * wander_speed_ratio * (1.0 - weapon_status.slow_fraction)
	var offset := _get_shot_offset(target)
	var lookahead := minf(speed * wander_left, shooting_range * 0.5)
	if (offset - wander_direction * lookahead).length() > shooting_range:
		wander_direction = offset.normalized().rotated(randf_range(-PI / 3.0, PI / 3.0))
	return wander_direction * speed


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
	gumball.scale = Vector2.ONE * bullet_scale
	gumball.spin_degrees_per_second = bullet_spin_speed
	var texture: Texture2D = bullet_textures.pick_random() if not bullet_textures.is_empty() else null
	get_parent().add_child(gumball)
	gumball.global_position = muzzle.global_position
	GameAudio.play_sound("泡泡糖机发射")
	gumball.launch(self, offset, shot_hit_effect, texture)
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
