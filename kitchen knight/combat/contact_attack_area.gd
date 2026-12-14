extends "res://combat/attack_area.gd"


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	var source := get_parent() as Node2D
	if source == null or not source.is_in_group(&"enemy"):
		return
	if body == source or not body.is_in_group(target_group) or hit_effect == null:
		return

	var offset := body.global_position - source.global_position
	hit_effect.apply_to(body, offset)
