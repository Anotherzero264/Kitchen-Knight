extends Resource
class_name WeaponHit
const HitParticles = preload("res://combat/hit_particles.gd")
@export_enum("无", "斩击", "重击") var impact_visual := 0

@export_range(0.0, 100.0, 0.5) var damage: float = 1.0
@export_range(0.0, 4000.0, 5.0) var knockback_speed: float = 250.0
@export_range(0, 100, 1) var burn_damage_per_second: int = 0
@export_range(0.0, 20.0, 0.1, "suffix:s") var burn_seconds: float = 0.0
@export_range(0.0, 1.0, 0.01) var slow_fraction: float = 0.0
@export_range(0.0, 20.0, 0.1, "suffix:s") var slow_seconds: float = 0.0


func apply_to(target: Node2D, offset_from_attacker: Vector2) -> bool:
	if target.has_method(&"receive_weapon_hit"):
		var knockback_velocity := offset_from_attacker.normalized() * knockback_speed
		var accepted: Variant = target.call(&"receive_weapon_hit", damage, knockback_velocity)
		if accepted is bool and not accepted:
			return false
		if impact_visual > 0 and is_instance_valid(target):
			HitParticles.spawn(target, target.global_position, Color("#e5b5ff") if impact_visual == 1 else Color("#ffd387"), impact_visual, offset_from_attacker)
		if (
			(burn_seconds > 0.0 or slow_seconds > 0.0)
			and is_instance_valid(target)
			and target.has_method(&"receive_weapon_status")
		):
			target.call(&"receive_weapon_status", self)
		return true
	return false
