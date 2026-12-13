extends Node2D

const AttackArea = preload("res://combat/attack_area.gd")

@export var speed: float = 850.0
@export var lifetime: float = 1.2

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

	global_position += direction * speed * delta


func _on_enemy_hit(_enemy: Node2D, _offset: Vector2) -> void:
	_expire()


func _expire() -> void:
	attack_area.end_attack()
	queue_free()
