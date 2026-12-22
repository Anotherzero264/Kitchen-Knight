extends "res://weapon/gun.gd"

const Cloud = preload("res://combat/pepper_cloud.gd")

@export_group("Pepper Smoke")
@export_range(0.0, 100.0, 0.5, "suffix:%") var slow_percent := 10.0
@export_range(0.0, 50.0, 0.05) var damage_per_second := 0.5
@export_range(0.5, 15.0, 0.1, "suffix:s") var duration := 4.0
## Visual settling time. Damage and slow still end at Duration.
@export_range(1.0, 30.0, 0.5, "suffix:s") var settling_seconds := 10.0
## 大颗粒最晚落地时间。同组内越大落得越快，用时为设定值的 55% 到 100%，不超过粉雾持续时间。
@export_range(0.1, 30.0, 0.1, "suffix:s") var coarse_fall_seconds := 6.0
## 小颗粒最晚落地时间。同组内越大落得越快，用时为设定值的 55% 到 100%，不超过粉雾持续时间。
@export_range(0.1, 30.0, 0.1, "suffix:s") var fine_fall_seconds := 10.0
@export_range(30.0, 600.0, 5.0, "suffix:px") var radius := 230.0
@export_range(0.1, 2.0, 0.05, "suffix:s") var spread_seconds := 0.65
@export var smoke_material: ShaderMaterial
@onready var bottle_rest_x := bottle_sprite.position.x


func _aim_at_mouse() -> void:
	var side := 1.0 if get_global_mouse_position().x >= global_position.x else -1.0
	bottle_sprite.flip_h = side > 0.0
	bottle_sprite.position.x = -bottle_rest_x if bottle_sprite.flip_h else bottle_rest_x
	var tilt := smoothstep(0.0, 0.24, cooldown)
	global_rotation = side * lerpf(1.58, 2.13, tilt)


func _emit_projectile() -> void:
	_aim_at_mouse()
	var cloud := Cloud.new()
	cloud.material = smoke_material.duplicate()
	cloud.duration = duration
	cloud.settling_seconds = maxf(duration, settling_seconds)
	cloud.coarse_fall_seconds = minf(coarse_fall_seconds, cloud.settling_seconds)
	cloud.fine_fall_seconds = minf(fine_fall_seconds, cloud.settling_seconds)
	cloud.radius = radius
	cloud.slow = slow_percent / 100.0
	cloud.dps = damage_per_second
	cloud.spread_seconds = spread_seconds
	get_tree().current_scene.add_child(cloud)
	cloud.global_position = Vector2(muzzle.global_position.x, global_position.y + 65.0)
