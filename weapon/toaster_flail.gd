extends Node2D

signal shot_fired(duration: float, body_attack_offset: float)

const AttackArea = preload("res://combat/attack_area.gd")
const HAND_REACH := 62.0
const SEGMENTS := 22
const SUBSTEPS := 4
const TOAST := preload("res://asset/weapon/toaster/toaster_0001.png")
const PRESSED := preload("res://asset/weapon/toaster/toaster_0002.png")
const EMPTY := preload("res://asset/weapon/toaster/toaster_0005.png")
const LooseToast := preload("res://weapon/loose_toast.gd")

@export_group("Toast")
## 每次弹出面包增加的转速，单位为圈/秒。
@export_range(0.1, 2.0, 0.05) var boost_per_shot := 0.65
## 额外转速越高，衰减越快。
@export_range(0.01, 2.0, 0.01) var boost_decay := 0.24
@export_range(0.0, 2.0, 0.01) var high_speed_decay := 0.28
@export_range(50, 800, 10, "suffix:px") var toast_distance := 240.0
@export_range(0.1, 1.5, 0.05, "suffix:s") var toast_flight_time := 0.4
@export_range(40, 250, 5, "suffix:px") var pickup_radius := 115.0
## 从弹射开始计时，最早在面包落地时自动装填。
@export_range(0.5, 30.0, 0.1, "suffix:s") var auto_reload_seconds := 5.0
## 自动装填后，地上面包和阴影的淡出时间。
@export_range(0.1, 3.0, 0.05, "suffix:s") var toast_fade_seconds := 0.8

@export_group("Flail")
## 插头与机身之间的最大线长。
@export_range(100, 600, 5, "suffix:px") var cord_length := 255.0
## 松线被压弯时的回弹强度。越小越容易弯折。
@export_range(0.0, 1.0, 0.01) var cord_stiffness := 0.08
## 松线时，手每扫过 1 像素能带起多少松弛的电线。0 关闭自动收线。
@export_range(0.0, 1.5, 0.05) var slack_pickup := 0.75
## 线还没拉直时，手腕动作通过弯曲电线传到机身的最大比例。
@export_range(0.0, 0.25, 0.005) var slack_pull := 0.085
## 达到当前放出线长的这个比例后，开始传递完整的甩动动作。
@export_range(0.8, 0.99, 0.01) var tension_threshold := 0.93
## 握住插头的手每秒的目标转数。机身只通过电线受力。
@export_range(0.3, 2.5, 0.05) var turns_per_second := 1.55
@export_range(0.1, 2.0, 0.05, "suffix:s") var windup_seconds := 0.55
@export_range(0.1, 3.0, 0.05, "suffix:s") var coast_seconds := 0.48
## 松开攻击后的减速倍率。越小滑行越久，1 恢复原来的制动速度。
@export_range(0.1, 1.0, 0.05) var release_drag := 0.45
## 松开攻击后手腕顺势随摆的时间，期间不再主动加速机身。
@export_range(0.0, 0.5, 0.01, "suffix:s") var follow_through := 0.22
## 机身惯性。1 为原手感，越大越能保持原来的速度和朝向，不改变手腕转速。
@export_range(1.0, 2.5, 0.05) var head_inertia := 1.4
## 松手和拖行时的地面摩擦减速度，越大越快停住。
@export_range(0, 10000, 100, "suffix:px/s²") var ground_friction := 3600.0
@export_range(0.0, 1.0, 0.05) var wall_bounce := 0.32
@export var clockwise := false
## 每圈甩向鼠标时的加速幅度。设为 0 可关闭方向加速。
@export_range(0.0, 0.35, 0.01) var swing_variation := 0.18
## 手腕起转与电线拉紧后传力的响应时间。
@export_range(0.04, 0.3, 0.01, "suffix:s") var drive_response := 0.12
@export_group("Impact")
@export var hit_effect: WeaponHit
## 达到该机身速度时使用原始击退和命中间隔。
@export_range(100, 6000, 50, "suffix:px/s") var reference_speed := 3000.0
## 相对挥动方向的径向外推分量。0 沿挥动方向，1 时正切命中向外偏约 45°。
@export_range(0.0, 3.0, 0.05) var outward_force := 0.85
@export_range(0.0, 0.12, 0.005, "suffix:s") var hitstop_seconds := 0.05
@export_range(50, 1500, 25, "suffix:px/s") var min_hit_speed := 425.0
@export_range(0.05, 1.0, 0.05, "suffix:s") var hit_interval := 0.3

@onready var head: CharacterBody2D = $Head
@onready var socket: Marker2D = $Head/CordSocket
@onready var socket_radius := socket.position.length()
@onready var attack: AttackArea = $Head/AttackArea
@onready var plug: Sprite2D = $Plug
@onready var plug_cord_exit: Marker2D = $Plug/CordExit
@onready var cord: Line2D = $Cord
@onready var toaster: Sprite2D = $Head/Toaster

var last_anchor: Vector2
var points := PackedVector2Array()
var previous := PackedVector2Array()
var spinning := false
var armed := false
var hit_times := {}
var bonus_turns := 0.0
@onready var player := get_parent() as CharacterBody2D
@onready var impact_effect := hit_effect.duplicate() as WeaponHit if hit_effect else null
var impact_left := 0.0
var hitstop_left := 0.0
var strike_point := Vector2.ZERO
var flash_left := 0.0
var angular_speed := 0.0
var swing_aim := Vector2.ZERO
var drive_time := 0.0
var hand_speed := 0.0
var hand_angle := 0.0
var slack_taken := 0.0


func _ready() -> void:
	points.resize(SEGMENTS + 1)
	previous.resize(SEGMENTS + 1)
	attack.set_physics_process(false)
	visible = false


func _reset_head() -> void:
	last_anchor = global_position
	head.position = Vector2.ZERO
	head.velocity = Vector2.ZERO
	angular_speed = 0.0
	drive_time = 0.0
	slack_taken = 0.0
	hitstop_left = 0.0
	flash_left = 0.0
	queue_redraw()
	var aim := global_position.direction_to(get_global_mouse_position())
	if aim.is_zero_approx():
		aim = Vector2.RIGHT
	var slack := minf(0.24 * cord_length, HAND_REACH)
	var distance := HAND_REACH + socket_radius + cord_length - slack
	for turn in [0.0, PI, PI / 2.0, -PI / 2.0]:
		var candidate := aim.rotated(turn) * distance
		if not head.test_move(head.global_transform, candidate):
			head.move_and_collide(candidate)
			break
	head.rotation = (-head.position).angle() - socket.position.angle()
	hand_angle = head.position.angle()
	hand_speed = 0.0
	plug.position = Vector2.from_angle(hand_angle) * HAND_REACH
	armed = false
	hit_times.clear()
	_update_cord(0.0, true)
	visible = true


func _physics_process(delta: float) -> void:
	var travel := global_position - last_anchor
	if not visible or travel.length() > 150.0:
		_reset_head()
		travel = Vector2.ZERO

	var held := Input.is_action_pressed(&"shoot")
	if held and not spinning:
		shot_fired.emit(0.22, 0.0)
	if spinning and not held:
		GameAudio.play_sound("面包机松手")
	spinning = held
	swing_aim = global_position.direction_to(get_global_mouse_position())
	if not spinning:
		drive_time = 0.0
	decay_boost(delta)
	if Input.is_action_just_pressed(&"eject_toast") and not is_instance_valid(player.loose_toast):
		_eject_toast()
	impact_left = maxf(0.0, impact_left - delta)
	if flash_left > 0.0:
		flash_left = maxf(0.0, flash_left - delta)
		queue_redraw()
	var recovery := delta * _speed_ratio()
	for id in hit_times.keys():
		hit_times[id] -= recovery
		if hit_times[id] <= 0.0:
			hit_times.erase(id)

	# Undo inherited player translation. The free head keeps its world momentum.
	head.global_position -= travel
	var anchor_velocity := travel / delta
	var step := delta / SUBSTEPS
	for i in SUBSTEPS:
		var anchor := last_anchor + travel * float(i + 1) / SUBSTEPS
		if hitstop_left > 0.0:
			hitstop_left = maxf(0.0, hitstop_left - step)
			var line := socket.global_position - anchor - plug.position
			var excess := line.length() - cord_length
			if excess > 0.0:
				head.move_and_collide(-line.normalized() * excess)
			continue
		var old_grip := plug.position
		_move_hand(anchor, step)
		var hand_velocity := anchor_velocity + (plug.position - old_grip) / step
		_integrate_head(anchor, anchor_velocity, hand_velocity, step)
		if armed:
			_scan_impact()
	last_anchor = global_position
	_update_cord(delta, false)
	toaster.texture = PRESSED if impact_left > 0.0 else TOAST
	if is_instance_valid(player.loose_toast):
		toaster.texture = EMPTY


func decay_boost(delta: float) -> void:
	var decay := boost_decay + high_speed_decay * bonus_turns * bonus_turns
	bonus_turns = move_toward(bonus_turns, 0.0, decay * delta)


func _eject_toast() -> void:
	GameAudio.play_sound("弹出面包")
	var radial := global_position.direction_to(head.global_position)
	var tangent := radial.rotated(PI / 2.0 if clockwise else -PI / 2.0)
	var slice := LooseToast.new()
	var room := player.get_parent()
	room.add_child(slice)
	player.loose_toast = slice
	slice.global_position = $Head/ToastExit.global_position
	var destination := slice.global_position - tangent * toast_distance
	if room.has_method("toast_landing_point"):
		destination = room.toast_landing_point(destination)
	slice.reload_left = auto_reload_seconds
	slice.fade_seconds = toast_fade_seconds
	slice.launch(player, destination, toast_flight_time, pickup_radius)
	bonus_turns += boost_per_shot
	head.velocity += tangent * TAU * boost_per_shot * head.position.length()
	armed = true


func _speed_ratio() -> float:
	return clampf(head.velocity.length() / reference_speed, 0.25, 3.0)


func _move_hand(anchor: Vector2, dt: float) -> void:
	if spinning:
		drive_time += dt
		var sign_dir := 1.0 if clockwise else -1.0
		var radial := Vector2.from_angle(hand_angle)
		var stroke := radial.dot(swing_aim)
		var desired := TAU * (turns_per_second + bonus_turns) * sign_dir * (1.0 + swing_variation * stroke)
		var buildup := smoothstep(0.0, windup_seconds, drive_time)
		hand_speed = lerpf(hand_speed, desired * lerpf(0.65, 1.0, buildup), 1.0 - exp(-dt / drive_response))
		hand_angle += hand_speed * dt
	else:
		var brake := TAU * turns_per_second / maxf(follow_through, dt)
		hand_speed = move_toward(hand_speed, 0.0, brake * dt) if follow_through > 0.0 else 0.0
		hand_angle += hand_speed * dt
		var settle := 1.0 - smoothstep(0.0, TAU * turns_per_second, absf(hand_speed))
		hand_angle = rotate_toward(hand_angle, anchor.angle_to_point(socket.global_position), dt * 9.0 * settle)
	plug.position = Vector2.from_angle(hand_angle) * HAND_REACH


func _integrate_head(anchor: Vector2, anchor_velocity: Vector2, hand_velocity: Vector2, dt: float) -> void:
	var outward := anchor.direction_to(head.global_position)
	if outward.is_zero_approx():
		outward = Vector2.RIGHT
	var grip := anchor + plug.position
	var cable := socket.global_position - grip
	# Approximate slack gathered by the wrist sweep. Pay it back out as
	# the head moves away, without changing the maximum cable reach.
	var wrist_travel := (hand_velocity - anchor_velocity).length() * dt
	if spinning:
		slack_taken = minf(slack_taken + wrist_travel * slack_pickup, maxf(0.0, cord_length - cable.length()))
	else:
		slack_taken = move_toward(slack_taken, 0.0, dt * cord_length * 3.0)
	var free_length := maxf(1.0, cord_length - slack_taken)
	var ratio := cable.length() / free_length
	var taut := smoothstep(tension_threshold, 1.0, ratio)
	var pull := lerpf(slack_pull * smoothstep(0.05, tension_threshold, ratio), 1.0, taut)
	if spinning and pull > 0.0:
		# Transfer the measured wrist motion only as the free span straightens.
		var tangent := -cable.normalized().orthogonal()
		var wrist_rate := plug.position.cross(hand_velocity - anchor_velocity) / plug.position.length_squared()
		var relative_speed := (head.velocity - hand_velocity).dot(tangent)
		var lag := cable.angle_to(plug.position)
		var sweep := wrist_rate + clampf(lag * 3.5, -absf(wrist_rate), absf(wrist_rate))
		var slip := sweep * cable.length() - relative_speed
		head.velocity += tangent * slip * (1.0 - exp(-dt * pull / (drive_response * head_inertia)))
		armed = true
	else:
		var drag_step := dt * release_drag if armed and not spinning else dt
		head.velocity *= exp(-2.0 * drag_step / (coast_seconds * head_inertia))
		head.velocity = head.velocity.move_toward(Vector2.ZERO, ground_friction * drag_step)
		if head.velocity.length() < min_hit_speed:
			armed = false
		if head.velocity.length() < 5.0:
			head.velocity = Vector2.ZERO

	# A slack cable cannot push. Only remove outward relative velocity at tension.
	var next := head.global_position + head.velocity * dt
	var offset := next - anchor
	# The player can push a slack head while walking towards it.
	if offset.length() < HAND_REACH + socket_radius:
		next = anchor + outward * (HAND_REACH + socket_radius)
		var inward := (head.velocity - anchor_velocity).dot(outward)
		head.velocity -= outward * minf(0.0, inward)
	# Tension acts at the side socket. With slack, floor friction alone
	# slows the body's rotation; walking around it cannot turn it.
	var arm := socket.position.rotated(head.rotation)
	var line := next + arm - grip
	if line.length() > cord_length:
		var pull_angle := arm.angle_to(-line)
		angular_speed += (pull_angle * 950.0 - angular_speed * 43.0) * dt / head_inertia
	else:
		angular_speed = move_toward(angular_speed, 0.0, 110.0 * dt / head_inertia)
	head.rotation += angular_speed * dt
	arm = socket.position.rotated(head.rotation)
	line = next + arm - grip
	if line.length() > cord_length:
		outward = line.normalized()
		next = grip + outward * cord_length - arm
		var socket_velocity := head.velocity + Vector2(-arm.y, arm.x) * angular_speed
		var escaping := (socket_velocity - hand_velocity).dot(outward)
		head.velocity -= outward * maxf(0.0, escaping)
	var collision := head.move_and_collide(next - head.global_position)
	if collision:
		var normal := collision.get_normal()
		var approach := head.velocity.dot(normal)
		if approach < 0.0:
			head.velocity -= normal * approach * (1.0 + wall_bounce)
			if impact_left <= 0.0 and -approach >= min_hit_speed:
				GameAudio.play_sound("面包机撞墙", "", 100)
			impact_left = 0.09


func _scan_impact() -> void:
	if head.velocity.length() < min_hit_speed or hit_effect == null:
		return
	var swing := head.velocity.normalized()
	impact_effect.knockback_speed = hit_effect.knockback_speed * _speed_ratio()
	var struck := false
	for enemy in attack.get_targets_in_shape(&"enemy"):
		var id := enemy.get_instance_id()
		if hit_times.has(id):
			continue
		hit_times[id] = hit_interval
		var normal := head.global_position.direction_to(enemy.global_position)
		var radial := (get_parent() as Node2D).global_position.direction_to(enemy.global_position)
		# A glancing hit should leave the orbit instead of following the head.
		var direction := (swing + radial * outward_force).normalized()
		if direction.is_zero_approx():
			direction = radial
		if not impact_effect.apply_to(enemy, direction):
			continue
		struck = true
		strike_point = head.global_position + normal * 55.0
	if struck:
		GameAudio.play_sound("面包机命中", "", 50)
		head.velocity *= 1.0 - 0.37 / head_inertia
		hitstop_left = hitstop_seconds
		flash_left = 0.115
		impact_left = 0.12
		queue_redraw()


func _draw() -> void:
	if flash_left <= 0.0:
		return
	var center := to_local(strike_point)
	var u := 1.0 - flash_left / 0.115
	for i in 9:
		var ray := Vector2.from_angle(TAU * i / 9.0 + 0.25)
		var base := center + ray * u * 74.0
		var wing := ray.orthogonal() * (1.0 - u) * 12.0
		var tip := base + ray * (95.0 if i % 2 else 58.0) * (1.0 - u)
		draw_colored_polygon(PackedVector2Array([base - wing, base + wing, tip]), Color(1, 0.78, 0.3, 1.0 - u))
	draw_circle(center, 37.0 * (1.0 - u), Color(1, 0.97, 0.84, 1.0 - u))


func _update_cord(dt: float, reset: bool) -> void:
	var direction := plug.global_position.direction_to(socket.global_position)
	plug.rotation = direction.angle() - PI / 2.0
	var start := plug_cord_exit.global_position
	var end := socket.global_position
	var free_length := maxf(1.0, cord_length - slack_taken)
	# Verlet integration for the lightweight cable between the two massive ends.
	if start.distance_to(end) >= free_length - 0.5:
		for i in SEGMENTS + 1:
			var point := start.lerp(end, float(i) / SEGMENTS)
			previous[i] = points[i]
			points[i] = point
	elif reset:
		# A circular arc of about 2.50 radians spans 76% of its length.
		var arc := 2.50
		var arc_radius := cord_length / arc
		var midpoint := (start + end) * 0.5
		for i in SEGMENTS + 1:
			var a := arc * (float(i) / SEGMENTS - 0.5)
			points[i] = midpoint + direction * sin(a) * arc_radius
			points[i] += direction.orthogonal() * (cos(a) - cos(arc * 0.5)) * arc_radius
			previous[i] = points[i]
	else:
		for i in range(1, SEGMENTS):
			var old := points[i]
			points[i] += (old - previous[i]) * exp(-9.0 * dt)
			previous[i] = old
	var length_per_link := free_length / SEGMENTS
	for iteration in 20:
		points[0] = start
		points[SEGMENTS] = end
		for i in SEGMENTS:
			var link := points[i + 1] - points[i]
			var correction := link - link.normalized() * length_per_link
			if link.length_squared() < length_per_link * length_per_link:
				correction *= cord_stiffness
			if i != 0:
				points[i] += correction * (1.0 if i == SEGMENTS - 1 else 0.5)
			if i != SEGMENTS - 1:
				points[i + 1] -= correction * (1.0 if i == 0 else 0.5)
	# Under sudden tension, bound any stretch left by the discrete solver.
	var path_length := 0.0
	for i in SEGMENTS:
		path_length += points[i].distance_to(points[i + 1])
	var chord := start.distance_to(end)
	if path_length > free_length + 0.5 and path_length > chord:
		var pull := clampf((path_length - free_length) / (path_length - chord), 0.0, 1.0)
		for i in range(1, SEGMENTS):
			points[i] = points[i].lerp(start.lerp(end, float(i) / SEGMENTS), pull)
	var local := PackedVector2Array()
	for point in points:
		local.append(to_local(point))
	cord.points = local
