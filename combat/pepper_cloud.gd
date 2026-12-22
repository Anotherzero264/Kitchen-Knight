extends ColorRect

# Maximum mist extent in radii: (1.03 + 0.23) * 1.4 + 0.5 = 2.264.
const DRAW_DIAMETER := 4.6

var duration: float
var settling_seconds: float
var coarse_fall_seconds: float
var fine_fall_seconds: float
var radius: float
var slow: float
var dps: float
var spread_seconds: float
var age := 0.0


func _ready() -> void:
	add_to_group(&"pepper_cloud")
	process_physics_priority = -10
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 1
	material.set_shader_parameter("draw_diameter", DRAW_DIAMETER)
	material.set_shader_parameter("lifetime", settling_seconds)
	material.set_shader_parameter("phase", randf() * TAU)


func _physics_process(delta: float) -> void:
	var step := clampf(duration - age, 0.0, delta)
	age += delta
	var progress := 1.0 - pow(1.0 - minf(age / spread_seconds, 1.0), 3.0)
	var center := global_position + size * 0.5
	var reach := radius * lerpf(0.12, 1.0, progress)
	size = Vector2.ONE * radius * DRAW_DIAMETER
	global_position = center - size * 0.5
	# Start with dispersed dust while the gameplay radius grows as before.
	var visual_age := lerpf(0.5, settling_seconds, minf(age / settling_seconds, 1.0))
	var spread := 1.0 - 0.88 * pow(1.0 - minf(visual_age / spread_seconds, 1.0), 3.0)
	material.set_shader_parameter("spread", spread)
	material.set_shader_parameter("age", visual_age)
	material.set_shader_parameter("coarse_progress", minf(age / coarse_fall_seconds, 1.0))
	material.set_shader_parameter("fine_progress", minf(age / fine_fall_seconds, 1.0))
	if age >= settling_seconds:
		GameAudio.play_sound("胡椒消散")
		queue_free()
	if step <= 0.0:
		return
	for enemy in get_tree().get_nodes_in_group(&"enemy"):
		if center.distance_squared_to(enemy.global_position) <= reach * reach:
			enemy.expose_to_pepper(slow, dps * step)
