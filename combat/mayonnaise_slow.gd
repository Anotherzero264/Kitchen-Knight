extends Node2D

const SPLASH_SHADER = preload("res://combat/mayonnaise_slow.gdshader")
const MAX_SPLASHES := 12
var enemy: Node2D
var overlay := Sprite2D.new()
var overlay_material := ShaderMaterial.new()
var splashes: Array[Dictionary] = []
var strength := 0.0
var fish_material: ShaderMaterial
var fish_horizontal := false

func _ready() -> void:
	overlay_material.shader = SPLASH_SHADER
	overlay.material = overlay_material
	overlay.z_index = 1
	add_child(overlay)
	if enemy.is_in_group("fish_boss"):
		fish_material = enemy.sprite.material as ShaderMaterial
		overlay.hide()
	_sync_art()

func _sync_art() -> void:
	var art: Node2D = enemy.sprite
	if art is AnimatedSprite2D:
		overlay.texture = art.sprite_frames.get_frame_texture(art.animation, art.frame)
		overlay.centered = art.centered
		overlay.offset = art.offset
		overlay.flip_h = art.flip_h
		overlay.flip_v = art.flip_v
	elif art is Sprite2D:
		overlay.texture = art.texture
		overlay.centered = art.centered
		overlay.offset = art.offset
		overlay.flip_h = art.flip_h
		overlay.flip_v = art.flip_v

func add_splash(world_point: Vector2) -> void:
	_sync_art()
	if overlay.texture == null:
		return
	var art: Node2D = enemy.sprite
	var rect := overlay.get_rect()
	var point := art.to_local(world_point)
	# Project grazing hits onto the visible sprite region so the splash remains attached.
	point = point.clamp(rect.position + rect.size * 0.12, rect.end - rect.size * 0.12)
	if overlay.flip_h:
		point.x = 2.0 * rect.get_center().x - point.x
	if overlay.flip_v:
		point.y = 2.0 * rect.get_center().y - point.y
	var size: float = enemy.mayo_splash_radius / maxf(0.1, absf(art.global_scale.x))
	if fish_material:
		var atlas := overlay.texture as AtlasTexture
		fish_horizontal = atlas.region.size.x > atlas.region.size.y
		var frame_rect := Rect2(rect.position + atlas.margin.position, atlas.region.size)
		point = (point - frame_rect.position) / frame_rect.size
		if fish_horizontal:
			point = Vector2(point.y, 1.0-point.x)
	if splashes.size() >= MAX_SPLASHES:
		splashes.pop_front()
	splashes.append({"point": point, "size": size * randf_range(0.76, 1.15), "seed": randf() * TAU, "age": 0.0})
	strength = 1.0

func _process(delta: float) -> void:
	if not is_instance_valid(enemy):
		queue_free()
		return
	_sync_art()
	var active: bool = enemy.health > 0 and enemy.weapon_status.slow_remaining > 0.0
	strength = move_toward(strength, 1.0 if active else 0.0, delta / enemy.mayo_fade_seconds)
	if strength <= 0.0:
		if fish_material:
			fish_material.set_shader_parameter("mayo_count", 0)
		queue_free()
		return
	var packed := PackedVector4Array()
	var rect := overlay.get_rect()
	if fish_material:
		var atlas := overlay.texture as AtlasTexture
		fish_horizontal = atlas.region.size.x > atlas.region.size.y
		fish_material.set_shader_parameter("mayo_frame", Vector4(atlas.region.position.x, atlas.region.position.y, atlas.region.size.x, atlas.region.size.y))
		fish_material.set_shader_parameter("mayo_horizontal", fish_horizontal)
	for splash in splashes:
		splash.age += delta
		var p: Vector2 = splash.point
		if overlay.flip_h and not fish_material:
			p.x = 2.0 * rect.get_center().x - p.x
		if overlay.flip_v and not fish_material:
			p.y = 2.0 * rect.get_center().y - p.y
		var size: float = splash.size * lerpf(0.52, 1.0, smoothstep(0.0, 0.14, splash.age))
		packed.append(Vector4(p.x, p.y, size, splash.seed))
	var count := packed.size()
	packed.resize(MAX_SPLASHES)
	if fish_material:
		fish_material.set_shader_parameter("mayo_splashes", packed)
		fish_material.set_shader_parameter("mayo_count", count)
		fish_material.set_shader_parameter("mayo_strength", strength * enemy.mayo_opacity)
		fish_material.set_shader_parameter("mayo_tint", enemy.mayo_color)
		return
	overlay_material.set_shader_parameter("splashes", packed)
	overlay_material.set_shader_parameter("splash_count", count)
	overlay_material.set_shader_parameter("strength", strength * enemy.mayo_opacity)
	overlay_material.set_shader_parameter("tint", enemy.mayo_color)
