extends Node2D

const TRAIL_SHADER = preload("res://enemy/fish_sauce_trail.gdshader")
const TILE_SIZE := 384.0
const MAX_SAMPLES := 128
const TILE_MARGIN := 48.0

var texture: Texture2D
var lifetime := 4.0
var fade_seconds := 1.1
var sauce_color := Color("702811")
var rim_color := Color("88341c")
var glint_color := Color("efae95")
var gloss := 0.85
var opacity := 0.65
var slow_fraction := 0.0
var groove_width := 0.35
var groove_strength := 0.90
var samples: Array[Dictionary] = []
var tiles: Dictionary = {}
var elapsed := 0.0
var connect_next := false


func _ready() -> void:
	add_to_group(&"fish_sauce_trails")


func shape_pool(pool: Dictionary, beats: float, growth: float, variation: float) -> void:
	# Accumulate each slap's contribution in pixels. The weights sum to one,
	# so even the least favoured direction never loses ground.
	var waves := Vector4.ZERO
	for i in ceili(beats):
		var phase := float(pool.rotation) + i * 0.53 + 0.55 * sin(i * 2.4)
		var push := Vector4(cos(phase), sin(phase * 1.68), cos(phase * 2.83), sin(phase * 4.07))
		waves += push * Vector4(0.34, 0.30, 0.22, 0.14) * minf(1.0, beats - i)
	pool.waves = waves * (0.87 * growth * variation)


func slow_at(point: Vector2) -> float:
	if slow_fraction <= 0.0 or opacity <= 0.0 or not is_visible_in_tree():
		return 0.0
	# Match the swept ellipse before cosmetic ripples and the shallow groove.
	for entry in samples:
		var radius: Vector2 = entry.radius
		if radius.x <= 0.0 or radius.y <= 0.0:
			continue
		var offset := (point - Vector2(entry.center)) / radius
		var span := Vector2(entry.link) / radius
		var u := clampf(offset.dot(span) / maxf(span.length_squared(), 0.000001), 0.0, 1.0)
		var edge := 0.87
		if entry.direction == Vector2.ZERO:
			# Same radial contour as the stationary puddle in the shader.
			var relative := point - Vector2(entry.center)
			var a := relative.angle() + float(entry.rotation)
			var waves: Vector4 = entry.waves
			var extra := waves.dot(Vector4(sin(3.0*a), sin(5.0*a+1.3), sin(8.0*a-0.8), sin(13.0*a+2.1)))
			edge += extra * (Vector2.from_angle(relative.angle()) / radius).length()
		if (offset - span * u).length_squared() > edge * edge:
			continue
		if lerpf(entry.time, entry.start_time, u) + lifetime > elapsed:
			return slow_fraction
	return 0.0


func deposit(center: Vector2, extent: Vector2, direction: Vector2) -> void:
	var radius := extent * 0.5
	var link := Vector2.ZERO
	var start_time := elapsed
	if connect_next and not samples.is_empty():
		var previous := samples.back() as Dictionary
		var delta_pos: Vector2 = previous.center - center
		if delta_pos.length() <= maxf(28.0, radius.y * 1.25):
			link = delta_pos
			start_time = previous.time
	samples.append({"center": center, "radius": radius, "direction": direction.normalized(),
		"rotation": fposmod(center.x * 0.021 + center.y * 0.037 + elapsed, TAU), "waves": Vector4.ZERO,
		"link": link, "time": elapsed, "start_time": start_time, "expires": elapsed + lifetime})
	connect_next = true


func _process(delta: float) -> void:
	elapsed += delta
	while not samples.is_empty() and samples[0].expires <= elapsed:
		samples.pop_front()
	var groups := {}
	for sample_data in samples:
		var center: Vector2 = sample_data.center
		var radius: Vector2 = sample_data.radius
		# Neighbors must receive the same nearby fields, even just outside a tile.
		var link: Vector2 = sample_data.link
		var reach := radius + link.abs() + Vector2.ONE * TILE_MARGIN
		if sample_data.direction == Vector2.ZERO:
			reach += Vector2.ONE * Vector4(sample_data.waves).abs().dot(Vector4.ONE)
		var first := Vector2i(((center - reach) / TILE_SIZE).floor())
		var last := Vector2i(((center + reach) / TILE_SIZE).floor())
		for y in range(first.y, last.y + 1):
			for x in range(first.x, last.x + 1):
				var key := Vector2i(x, y)
				if not groups.has(key):
					groups[key] = []
				groups[key].append(sample_data)
	for key in tiles.keys():
		if not groups.has(key):
			tiles[key].queue_free()
			tiles.erase(key)
	for key in groups:
		var tile := _get_tile(key)
		var origin := Vector2(key) * TILE_SIZE
		var packed := PackedVector4Array()
		var grooves := PackedVector4Array()
		var links := PackedVector4Array()
		var waves := PackedVector4Array()
		var entries: Array = groups[key]
		for i in range(maxi(0, entries.size() - MAX_SAMPLES), entries.size()):
			var entry: Dictionary = entries[i]
			var pos: Vector2 = entry.center - origin
			var radius: Vector2 = entry.radius
			var axis: Vector2 = entry.direction
			var along := maxf(radius.dot(axis.abs()) * 0.42, 24.0)
			# Project the ground ellipse onto the normal of the travel path.
			var cross := maxf(3.0, (radius * axis.orthogonal()).length() * groove_width)
			packed.append(Vector4(pos.x, pos.y, radius.x, radius.y))
			waves.append(entry.waves)
			grooves.append(Vector4(axis.x, axis.y, entry.rotation if axis == Vector2.ZERO else along, cross))
			var link: Vector2 = entry.link
			var fade := minf(lifetime, fade_seconds)
			links.append(Vector4(link.x, link.y, smoothstep(0.0, fade, entry.expires - elapsed),
				smoothstep(0.0, fade, entry.start_time + lifetime - elapsed)))
		var count := packed.size()
		packed.resize(MAX_SAMPLES)
		grooves.resize(MAX_SAMPLES)
		links.resize(MAX_SAMPLES)
		waves.resize(MAX_SAMPLES)
		tile.material.set_shader_parameter(&"pool_waves", waves)
		tile.material.set_shader_parameter(&"trail_opacity", opacity)
		tile.material.set_shader_parameter(&"sample_count", count)
		tile.material.set_shader_parameter(&"samples", packed)
		tile.material.set_shader_parameter(&"grooves", grooves)
		tile.material.set_shader_parameter(&"links", links)


func _get_tile(key: Vector2i) -> Sprite2D:
	if tiles.has(key):
		return tiles[key]
	var tile := Sprite2D.new()
	tile.texture = texture
	tile.centered = false
	var shader_material := ShaderMaterial.new()
	shader_material.shader = TRAIL_SHADER
	shader_material.set_shader_parameter(&"tile_origin", Vector2(key) * TILE_SIZE)
	shader_material.set_shader_parameter(&"tile_size", TILE_SIZE)
	shader_material.set_shader_parameter(&"sauce_color", sauce_color)
	shader_material.set_shader_parameter(&"rim_color", rim_color)
	shader_material.set_shader_parameter(&"glint_color", glint_color)
	shader_material.set_shader_parameter(&"gloss", gloss)
	shader_material.set_shader_parameter(&"groove_strength", groove_strength if groove_width > 0.0 else 0.0)
	tile.material = shader_material
	add_child(tile)
	tile.position = Vector2(key) * TILE_SIZE
	tile.scale = Vector2.ONE * TILE_SIZE / texture.get_size()
	tiles[key] = tile
	return tile
