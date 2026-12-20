extends "res://combat/attack_area.gd"


func _physics_process(_delta: float) -> void:
	for body in get_overlapping_bodies():
		_apply_contact_hit(body)


func _apply_contact_hit(body: Node2D) -> void:
	var source := get_parent() as Node2D
	if source == null or not source.is_in_group(&"enemy"):
		return
	if body == source or not body.is_in_group(target_group) or hit_effect == null:
		return

	var offset := body.global_position - source.global_position
	if hit_effect.apply_to(body, offset) and source.has_method(&"recoil_after_hit"):
		source.call(&"recoil_after_hit", offset)
