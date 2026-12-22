extends Area2D

signal enemy_hit(enemy: Node2D, offset_from_attacker: Vector2)

const WeaponHitResource = preload("res://combat/weapon_hit.gd")

@export var hit_effect: WeaponHitResource
@export var target_group: StringName = &"enemy"

@onready var hit_shape := get_node_or_null("CollisionShape2D") as CollisionShape2D

var attacker: Node2D
var hit_targets: Dictionary = {}


func begin_attack(source: Node2D) -> void:
	attacker = source
	hit_targets.clear()


func end_attack() -> void:
	attacker = null


func _physics_process(_delta: float) -> void:
	scan_hits()


func scan_hits() -> void:
	if not is_instance_valid(attacker):
		return

	for body in get_targets_in_shape(target_group):
		if not is_instance_valid(body) or body == attacker:
			continue

		var target_id := body.get_instance_id()
		if hit_targets.has(target_id):
			continue

		hit_targets[target_id] = true
		var offset := body.global_position - attacker.global_position
		if hit_effect != null:
			if hit_effect.apply_to(body, offset) and body.is_in_group(&"player"):
				if is_instance_valid(attacker) and attacker.has_method(&"recoil_after_hit"):
					attacker.call(&"recoil_after_hit", offset)
		if is_instance_valid(body):
			enemy_hit.emit(body, offset)
		if not is_instance_valid(attacker):
			break


func get_targets_in_shape(group: StringName) -> Array[Node2D]:
	var targets: Array[Node2D] = []
	if hit_shape == null or hit_shape.shape == null or hit_shape.disabled:
		return targets

	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = hit_shape.shape
	query.transform = hit_shape.global_transform
	query.collision_mask = collision_mask
	query.collide_with_bodies = true
	query.collide_with_areas = false

	var results := get_world_2d().direct_space_state.intersect_shape(query)
	for result in results:
		var body := result["collider"] as Node2D
		if is_instance_valid(body) and body.is_in_group(group):
			targets.append(body)

	return targets
