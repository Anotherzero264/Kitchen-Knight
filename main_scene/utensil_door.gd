
extends Node2D

# 上下门素材
const KNIFE = preload("res://asset/background/knife_closedpath.png")
const FORK = preload("res://asset/background/fork_closedpath.png")

# 左右门素材
const SIDE_KNIFE = preload("res://asset/background/knife_!!_02.png")
const SIDE_FORK = preload("res://asset/background/fork_!!_02.png")

const AURA_SHADER = preload("res://weapon/gatling_aura.gdshader")

@export_group("Door Animation")
@export_range(0.1, 2.0, 0.05) var duration := 0.55
@export_range(0.0, 600.0, 5.0) var flight_distance := 260.0
@export_range(0.0, 300.0, 5.0) var lift := 110.0

@export_group("Psychic Aura")
@export var aura_width := 8
@export var aura_adhesion := 0.7
@export var aura_flow := 4
@export var aura_flow_speed := 1.0

var openness := 0.0
var target_open := false
var flight_direction := Vector2.RIGHT
var door_direction := Vector2i.UP

var knife := Sprite2D.new()
var fork := Sprite2D.new()

var aura := Polygon2D.new()
var aura_material := ShaderMaterial.new()
var aura_color := Color.TRANSPARENT
var flow_clock := 0.0
var aura_initialized := false

static var distance_cache: Dictionary = {}


func _ready() -> void:
	if door_direction.x != 0:
		knife.texture = SIDE_KNIFE
		fork.texture = SIDE_FORK

		knife.flip_h = door_direction.x > 0
		fork.flip_h = door_direction.x > 0
	else:
		knife.texture = KNIFE
		fork.texture = FORK

	add_child(knife)
	add_child(fork)

	_update_visual()


func set_open(value: bool) -> void:
	target_open = value


func set_aura(value: Color) -> void:
	aura_color = value

	if value.a > 0.0 and not aura_initialized:
		_setup_aura()


func _process(delta: float) -> void:
	openness = move_toward(
		openness,
		1.0 if target_open else 0.0,
		delta / duration
	)

	flow_clock += delta * aura_flow_speed

	_update_visual()
	_update_aura()


func _update_visual() -> void:
	var t := smoothstep(0.0, 1.0, openness)

	knife.visible = openness < 0.999
	fork.visible = openness < 0.999

	var rise := sin(minf(t * 2.0, 1.0) * PI * 0.5) * lift
	var travel := smoothstep(0.15, 1.0, t) * flight_distance

	knife.position = flight_direction * travel + Vector2(0, -rise)
	fork.position = -flight_direction * travel + Vector2(0, -rise)

	knife.rotation = t * 0.65
	fork.rotation = -t * 0.65

	knife.modulate.a = 1.0 - smoothstep(0.30, 1.0, t)
	fork.modulate.a = knife.modulate.a


# 生成刀叉轮廓的距离场，复用加特林算法。
static func _distance_map(
	source: Texture2D,
	flipped: bool
) -> Texture2D:
	var key := source.resource_path + str(flipped)

	if distance_cache.has(key):
		return distance_cache[key]

	var art := source.get_image()

	if art.is_compressed():
		art.decompress()

	if flipped:
		art.flip_x()

	var w := art.get_width() + 128
	var h := art.get_height() + 128

	var pixels := PackedByteArray()
	pixels.resize(w * h)
	pixels.fill(252)

	for y in art.get_height():
		for x in art.get_width():
			if art.get_pixel(x, y).a >= 0.5:
				pixels[(y + 64) * w + x + 64] = 0

	for step: int in [1, -1]:
		var row := step * w

		for j in range(w + 1, pixels.size() - w - 1):
			var i := j if step == 1 else pixels.size() - 1 - j

			var straight := mini(
				pixels[i - step],
				pixels[i - row]
			) + 4

			var diagonal := mini(
				pixels[i - row - 1],
				pixels[i - row + 1]
			) + 6

			pixels[i] = mini(
				pixels[i],
				mini(straight, diagonal)
			)

	var field := Image.create_from_data(
		w, h, false, Image.FORMAT_R8, pixels
	)

	field.resize(
		w / 2, h / 2,
		Image.INTERPOLATE_BILINEAR
	)

	field.resize(
		w, h,
		Image.INTERPOLATE_BILINEAR
	)

	var result := ImageTexture.create_from_image(field)
	distance_cache[key] = result

	return result


func _setup_aura() -> void:
	aura_initialized = true

	aura.name = "PsychicAura"
	aura_material.shader = AURA_SHADER
	aura.material = aura_material

	add_child(aura)
	move_child(aura, 0)

	aura_material.set_shader_parameter(
		"bottle0",
		_distance_map(knife.texture, knife.flip_h)
	)

	aura_material.set_shader_parameter(
		"bottle1",
		_distance_map(fork.texture, fork.flip_h)
	)

	# 原 Shader 需要三个物体。
	# 使用空白距离场禁用第三个物体。
	var blank := Image.create(
		129, 129, false, Image.FORMAT_R8
	)
	blank.fill(Color.WHITE)

	aura_material.set_shader_parameter(
		"bottle2",
		ImageTexture.create_from_image(blank)
	)

	aura_material.set_shader_parameter(
		"rect2",
		Vector4(100000, 100000, 1, 1)
	)

	# 禁用加特林原本的念力手。
	aura_material.set_shader_parameter(
		"hands",
		Vector4(100000, 100000, 0, 0)
	)

	for i in range(3):
		aura_material.set_shader_parameter(
			"lag%d" % i,
			Vector2.ZERO
		)

	_update_aura()


func _update_aura() -> void:
	if not aura_initialized:
		return

	# 开门时提前淡出能量膜，
	# 避免距离场无法跟随刀叉旋转。
	var fade := 1.0 - smoothstep(
		0.0, 0.35, openness
	)

	aura.visible = aura_color.a > 0.0 and fade > 0.001

	if not aura.visible:
		return

	var knife_rect := Rect2(
		knife.position - knife.texture.get_size() * 0.5,
		knife.texture.get_size()
	)

	var fork_rect := Rect2(
		fork.position - fork.texture.get_size() * 0.5,
		fork.texture.get_size()
	)

	aura_material.set_shader_parameter(
		"rect0",
		Vector4(
			knife_rect.position.x,
			knife_rect.position.y,
			knife_rect.size.x,
			knife_rect.size.y
		)
	)

	aura_material.set_shader_parameter(
		"rect1",
		Vector4(
			fork_rect.position.x,
			fork_rect.position.y,
			fork_rect.size.x,
			fork_rect.size.y
		)
	)

	var tint := aura_color
	tint.a *= fade

	aura_material.set_shader_parameter("tint", tint)
	aura_material.set_shader_parameter("width_px", aura_width)
	aura_material.set_shader_parameter("adhesion", aura_adhesion)
	aura_material.set_shader_parameter("flow", aura_flow)
	aura_material.set_shader_parameter("clock", flow_clock)

	var bounds := knife_rect.merge(fork_rect)
	bounds = bounds.grow(aura_width + aura_flow + 22.0)

	aura.polygon = PackedVector2Array([
		bounds.position,
		Vector2(bounds.end.x, bounds.position.y),
		bounds.end,
		Vector2(bounds.position.x, bounds.end.y)
	])
