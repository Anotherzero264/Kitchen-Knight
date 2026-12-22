extends Node2D

var enemy: Node2D
var particles: Array[Dictionary] = []
var spawn_timer := 0.0
var flash_left := 0.0
var clock := 0.0

func _ready() -> void:
	z_index = 38
	top_level = true

func flash() -> void:
	flash_left = enemy.burn_flash_seconds

func _spawn() -> void:
	particles.append({
		"age": 0.0,
		"life": randf_range(enemy.burn_particle_lifetime * 0.75, enemy.burn_particle_lifetime * 1.25),
		"size": randf_range(enemy.burn_particle_min_size, maxf(enemy.burn_particle_min_size, enemy.burn_particle_max_size)),
		"x": randf_range(-enemy.burn_particle_spread, enemy.burn_particle_spread),
		"speed": randf_range(0.75, 1.25),
		"phase": randf() * TAU
	})

func _process(delta: float) -> void:
	if not is_instance_valid(enemy) or enemy.health <= 0:
		queue_free()
		return
	clock += delta
	flash_left = maxf(0.0, flash_left - delta)
	var art: Node2D = enemy.sprite
	var texture: Texture2D
	if art is AnimatedSprite2D:
		texture = art.sprite_frames.get_frame_texture(art.animation, art.frame)
	elif art is Sprite2D:
		texture = art.texture
	var height := 90.0
	if texture:
		height = texture.get_height() * absf(art.global_scale.y) * 0.5
	global_position = art.global_position - Vector2(0, height + enemy.burn_particle_head_gap)
	if enemy.weapon_status.burn_remaining > 0.0:
		spawn_timer -= delta
		while spawn_timer <= 0.0:
			_spawn()
			spawn_timer += 1.0 / enemy.burn_particle_rate
	for i in range(particles.size()-1,-1,-1):
		particles[i].age += delta
		if particles[i].age >= particles[i].life:
			particles.remove_at(i)
	if particles.is_empty() and enemy.weapon_status.burn_remaining <= 0.0:
		queue_free()
		return
	queue_redraw()

func _draw() -> void:
	if not is_instance_valid(enemy):
		return
	var flash_amount := flash_left / maxf(0.001, enemy.burn_flash_seconds)
	for p in particles:
		var t: float = p.age / p.life
		var alpha := smoothstep(0, 0.12, t) * (1.0 - smoothstep(0.38, 1.0, t))
		var center := Vector2(p.x + sin(clock * 3.0 + p.phase) * 5.0, -p.age * enemy.burn_particle_rise_speed * p.speed)
		var size: float = p.size / 40.0 * (1.0 - t * 0.22) * lerpf(1.0, enemy.burn_flash_scale, flash_amount)
		draw_set_transform(center, sin(clock * 3.5 + p.phase) * 0.12, Vector2.ONE * size)
		var tilt := sin(clock * 8.0 + p.phase) * 2.4
		var points := PackedVector2Array([Vector2(-15,12), Vector2(-20,1), Vector2(-16,-9), Vector2(-7,-14), Vector2(-4+tilt,-27), Vector2(4,-17), Vector2(5,-9), Vector2(13,-12), Vector2(17,-4), Vector2(19,9), Vector2(13,18), Vector2(0,21), Vector2(-12,17), Vector2(-15,12)])
		draw_colored_polygon(points, Color(1.0, 0.70, 0.13, alpha * (0.13 + 0.35 * flash_amount)))
		draw_polyline(points, Color(Color("#ffcb22").lerp(Color("#fff5b2"), flash_amount), alpha), 4.0 + flash_amount, true)
		var inner := PackedVector2Array([Vector2(0,11),Vector2(-6,5),Vector2(-4,-2),Vector2(2,-6),Vector2(1,2),Vector2(8,6),Vector2(5,12)])
		draw_polyline(inner, Color(1.0, 0.90, 0.42, alpha), 3.0, true)
	draw_set_transform(Vector2.ZERO)
