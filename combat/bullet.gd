extends Node2D

const AttackArea = preload("res://combat/attack_area.gd")
const HitParticles = preload("res://combat/hit_particles.gd")

@export var speed: float = 850.0
@export var lifetime: float = 1.2
@export var spin_degrees_per_second: float = 0.0
@export_flags_2d_physics var obstacle_collision_mask := 4

@onready var attack_area: AttackArea = $Area2D
@onready var sprite: Sprite2D = $Sprite2D

var direction := Vector2.RIGHT
var life_remaining := 0.0


func _ready() -> void:
	attack_area.enemy_hit.connect(_on_enemy_hit)


func launch(
	shooter: Node2D, travel_direction: Vector2, effect: WeaponHit, texture: Texture2D = null
) -> void:
	if texture != null:
		sprite.texture = texture

	direction = travel_direction.normalized()
	# The texture points down in the bullet scene.
	global_rotation = direction.angle() - PI / 2.0
	life_remaining = lifetime
	attack_area.hit_effect = effect
	attack_area.begin_attack(shooter)


func _physics_process(delta: float) -> void:
	life_remaining -= delta
	if life_remaining <= 0.0:
		_expire()
		return

	var motion := direction * speed * delta
	if _hits_obstacle(motion):
		GameAudio.play_sound("泡泡糖撞墙" if attack_area.target_group == &"player" else "酱汁撞墙", "", 40)
		_expire()
		return
	global_position += motion
	sprite.rotation += deg_to_rad(spin_degrees_per_second) * delta


func _hits_obstacle(motion: Vector2) -> bool:
	if obstacle_collision_mask == 0:
		return false
	var hit_shape := attack_area.hit_shape
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = hit_shape.shape
	query.transform = hit_shape.global_transform
	query.collision_mask = obstacle_collision_mask
	var space := get_world_2d().direct_space_state
	if not space.intersect_shape(query, 1).is_empty():
		return true
	query.motion = motion
	var fractions := space.cast_motion(query)
	return not fractions.is_empty() and fractions[0] < 1.0


func _on_enemy_hit(_enemy: Node2D, _offset: Vector2) -> void:
	if attack_area.target_group != &"player":
		var color := Color("#df543b")
		if sprite.texture.resource_path.ends_with("saucebullet_02.png"):
			color = Color("#ffce39")
		elif sprite.texture.resource_path.ends_with("saucebullet_03.png"):
			color = Color("#fff3dd")
			if is_instance_valid(_enemy) and _enemy.has_method("add_mayonnaise_splash"):
				_enemy.add_mayonnaise_splash(global_position)
		HitParticles.spawn(self, global_position, color, 0, direction)
	GameAudio.play_sound("泡泡糖命中" if attack_area.target_group == &"player" else "酱汁命中", "", 40)
	_expire()


func _expire() -> void:
	attack_area.end_attack()
	queue_free()
