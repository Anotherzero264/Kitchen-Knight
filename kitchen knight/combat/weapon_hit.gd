extends Resource
class_name WeaponHit

@export_range(0, 100, 1) var damage: int = 1
@export_range(0.0, 1200.0, 5.0) var knockback_speed: float = 250.0


func apply_to(target: Node2D, offset_from_attacker: Vector2) -> void:
	if target.has_method(&"receive_weapon_hit"):
		var knockback_velocity := offset_from_attacker.normalized() * knockback_speed
		target.call(&"receive_weapon_hit", damage, knockback_velocity)
