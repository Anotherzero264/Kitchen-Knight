extends Node2D

const Bullet = preload("res://combat/bullet.gd")
const UtensilDoor = preload("res://main_scene/utensil_door.gd")
var utensil_doors := {}
const Slime = preload("res://enemy/slime.tscn")
const Mint = preload("res://enemy/mint_slime.tscn")
const Machine = preload("res://enemy/gumball_machine.tscn")
const Burger = preload("res://enemy/burger.tscn")
const Encounter = preload("res://main_scene/encounter.gd")
const WeaponInfo = preload("res://main_scene/weapon_info.gd")
const TipMouse = preload("res://main_scene/tip_mouse.gd")
const CHEESE = preload("res://asset/frame/cheese.png")
const LOOT_SHADOW = preload("res://main_scene/ground_shadow.tscn")
const BAG_NORMAL = preload("res://asset/background/bag_closed_normal.png")
const BAG_RARE = preload("res://asset/background/bag_closed_rare.png")
const OPEN_NORMAL = preload("res://asset/background/bag_open_normal.png")
const OPEN_RARE = preload("res://asset/background/bag_open_rare.png")
const HEART = preload("res://asset/frame/heart_01.png")
const HALF := Vector2(1160, 600)
const ROOM_SIZES := [Vector2i.ONE, Vector2i(2,1), Vector2i(1,2), Vector2i(2,2)]
const ROOM_SCENES := [
	preload("res://main_scene/normal_room.tscn"),
	preload("res://main_scene/wide_room.tscn"),
	preload("res://main_scene/tall_room.tscn"),
	preload("res://main_scene/large_room.tscn"),
]
const DOOR_HALF := 155.0
const DIRECTIONS: Array[Vector2i] = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]
const BLOCK_NAMES := {
	Vector2i.UP: "up", Vector2i.DOWN: "down",
	Vector2i.LEFT: "left", Vector2i.RIGHT: "right"
}
const WALL_NAMES := {
	Vector2i.UP: "Top", Vector2i.DOWN: "Bottom",
	Vector2i.LEFT: "Left", Vector2i.RIGHT: "Right"
}

@export_group("Run")
@export var before_shop: Array[Encounter]
@export var after_shop: Array[Encounter]
@export var final_encounter: Encounter
@export var catalog: Array[WeaponInfo]
## 0 每局随机，其余值固定房间布局和酱料顺序。
@export var map_seed := 0
## 只影响扩展方向，0 表示立即跟随。
@export_range(0, 30, 0.5) var camera_follow_speed := 9.0
@export var randomize_layout := true
@export var debug_tools := false
@export_range(1, 1000) var debug_coins := 30
@export_range(0, 500) var spawn_clearance := 330.0
@export_range(10, 150) var door_trigger_inset := 90.0
@export_range(100, 400) var horizontal_entry := 240.0
@export_range(100, 400) var vertical_entry := 180.0
@export_range(0, 1, 0.01) var fade_out := 0.18
@export_range(0, 1, 0.01) var blackout := 0.1
@export_range(0, 1, 0.01) var fade_in := 0.22
@export_group("Loot")
@export_range(0, 1, 0.01) var coin_chance := 0.35
## 满血时敌人掉落爱心的概率。设为 0 关闭随机爱心。
@export_range(0, 1, 0.01) var heart_chance := 0.12
## 低血量时的掉率上限。设为与基础概率相同可关闭动态加成。
@export_range(0, 1, 0.01) var low_health_heart_chance := 0.48
## 剩余血量比例达到或低于该值时使用最高掉率。
@export_range(0, 0.95, 0.01) var low_health_ratio := 0.2
## 1 为线性增长，越大则加成越集中在低血量阶段。
@export_range(0.1, 5, 0.1) var heart_chance_exponent := 2.0
@export_range(1, 50) var coin_value := 1
@export_range(1, 20) var heal_amount := 1
@export_range(0, 100) var heal_price := 3
@export_range(50, 500) var interact_distance := 175.0
@export_range(50, 500) var magnet_distance := 210.0
@export_range(10, 2000) var magnet_speed := 850.0
@export_range(10, 150) var collect_distance := 70.0
@export_range(30, 160) var loot_size := 90.0
@export_group("Reward Bags")
@export_range(1, 5, 1) var reward_coin_multiplier := 1
@export_range(0.1, 1.0, 0.05) var bag_open_seconds := 0.35
@export_range(0.2, 2.0, 0.05) var fountain_seconds := 0.75
@export_range(50, 500) var fountain_radius := 240.0
@export_range(50, 400) var fountain_height := 180.0
@export var bag_burst_curve: Curve
@export_range(0.0, 1.0, 0.01) var loot_shadow_opacity := 0.28
@export var bag_collision_size := Vector2(230, 100)
@export_group("Combat")
@export_range(0.1, 0.7, 0.05) var food_health_ratio := 0.6
@export_range(0.0, 500.0, 5.0) var food_move_speed := 45.0
## 子弹碰撞轮廓向物品内部收缩的像素数。
@export_range(0, 80, 1, "suffix:px") var projectile_outline_inset := 24
## 仅面包机机身可越过上下墙面的距离。
@export_range(0, 110, 5, "suffix:px") var toaster_wall_margin := 60.0
@export_group("Scenery Shadows")
@export_range(0.0, 1.0, 0.01) var scenery_shadow_opacity := 0.19
@export_range(0.0, 24.0, 1.0) var scenery_shadow_softness := 5.0
@export var scenery_shadow_offset := Vector2(12, 14)

@onready var player: CharacterBody2D = $Player
@onready var black: ColorRect = $Overlay/Black
@onready var floor_art: Node2D = $Floor
@onready var floor_tutorial: Node2D = $Floor/Tutorial
@onready var normal_room: Node2D = $NormalRoom
@onready var camera: Camera2D = $Camera2D
@onready var camera_home := camera.position
var half_size := HALF
var door_centers: Dictionary[Vector2i, Vector2] = {}
var door_blocks: Dictionary[Vector2i, Node2D] = {}
var active_type := 0
@onready var walls: StaticBody2D = $NormalRoom/Walls
var toaster_walls: StaticBody2D
var room_positions: Array[Vector2i] = []
var blocker_projectile_bodies: Dictionary = {}
var texture_outlines: Dictionary = {}
var room := 0
var cleared: Array[int] = []
var spawned: Array[Node2D] = []
var remaining := 0
var transitioning := false


var coins := 0
var layout_rng := RandomNumberGenerator.new()
var run_seed: int
var sauces: Array[int] = []
@onready var loot_root := Node2D.new()
var loot: Array[Dictionary] = []
var bags: Array[Dictionary] = []
var nearby: Dictionary = {}
var visited: Array[int] = []
var tip_mouse_room := -1
var tip_mouse_landed := false
var tip_mouse_used := false
var boss_intro_played := false
@onready var hud = $RunHUD
@onready var tip_mouse: TipMouse = $TipMouse
@onready var boss_intro = $BossIntro


func _ready() -> void:
	BackgroundMusic.play_gameplay_music()
	player.died.connect(hud.finish.bind(false))
	run_seed = map_seed if map_seed != 0 else randi()
	add_child(loot_root)
	layout_rng.seed = run_seed
	sauces = [1, 2, 3]
	for i in range(2, 0, -1):
		var j := layout_rng.randi_range(0, i)
		var temp := sauces[i]
		sauces[i] = sauces[j]
		sauces[j] = temp
	_generate_layout()
	_prepare_shell()
	_start_run()


func _start_run() -> void:
	_enter(Vector2i.ZERO)


func _prepare_shell() -> void:
	half_size = Vector2(walls.get_node("Right").position.x - walls.get_node("Right").shape.size.x * 0.5,
		walls.get_node("Bottom").position.y - walls.get_node("Bottom").shape.size.y * 0.5)
	for direction in DIRECTIONS:
		var other := neighbor(room, direction)
		var slot := Vector2i.ZERO
		if other >= 0:
			slot = shared_cell(room,other) - room_positions[room]
		var second := slot.y if direction.x != 0 else slot.x
		var suffix := "2" if second == 1 else ""
		door_centers[direction] = normal_room.get_node("Entrances/" + WALL_NAMES[direction] + suffix).position
		door_blocks[direction] = normal_room.get_node("block/" + BLOCK_NAMES[direction] + suffix)
	_setup_door_collisions()
	_setup_toaster_walls()
	_setup_projectile_obstacles()
	_setup_scenery_shadows()


func _select_shell() -> void:
	var next := room_type(room)
	# Two rooms of the same large shape may use different doorway slots.
	if next == 0 and active_type == 0:
		return
	active_type = next
	var order := normal_room.get_index()
	remove_child(normal_room)
	normal_room.queue_free()
	normal_room = ROOM_SCENES[next].instantiate()
	add_child(normal_room)
	move_child(normal_room,order)
	walls = normal_room.get_node("Walls")
	_prepare_shell()


func _camera_target() -> Vector2:
	# Keep the normal room's wall margins, zoom and center offset.
	var travel := half_size - HALF
	return camera_home + player.position.clamp(-travel, travel)


func _process(delta: float) -> void:
	if active_type != 0:
		var weight := 1.0 - exp(-camera_follow_speed * delta) if camera_follow_speed > 0 else 1.0
		camera.position = camera.position.lerp(_camera_target(),weight)


func _physics_process(delta: float) -> void:
	if transitioning or player.health <= 0:
		return
	_collect(delta)
	if remaining > 0 or transitioning or get_tree().paused:
		return
	var movement := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	for direction in DIRECTIONS:
		if not _has_exit(direction):
			continue
		var axis := Vector2(direction)
		var delta_to_door := player.position - door_centers[direction]
		if delta_to_door.dot(axis) >= -door_trigger_inset and absf(delta_to_door.dot(axis.orthogonal())) <= DOOR_HALF and movement.dot(axis) > 0.0:
			_travel(direction)
			return


func shop_room() -> int:
	return before_shop.size() + 1


func last_room() -> int:
	return shop_room() + after_shop.size() + 1


func encounter_at(index: int) -> Encounter:
	if index == 0 or index == shop_room():
		return null
	if index == last_room():
		return final_encounter
	if index < shop_room():
		return before_shop[index - 1]
	return after_shop[index - shop_room() - 1]


func room_type(index: int) -> int:
	var data := encounter_at(index)
	return data.room_type if data else 0


func footprint(index: int) -> Rect2i:
	return Rect2i(room_positions[index], ROOM_SIZES[room_type(index)])


# Use the same shared row/column in both directions, including a two-cell overlap.
func shared_cell(index: int, other: int) -> Vector2i:
	var source := footprint(index)
	return room_positions[other].clamp(source.position, source.end - Vector2i.ONE)


# Edge contact requires at least one shared grid row or column.
func contact(a: Rect2i, b: Rect2i) -> Vector2i:
	for direction in DIRECTIONS:
		if Rect2i(a.position + direction, a.size).intersects(b):
			return direction
	return Vector2i.ZERO


func neighbor(index: int, direction: Vector2i) -> int:
	var source := footprint(index)
	for other in room_positions.size():
		if index != other and contact(source, footprint(other)) == direction:
			return other
	return -1


func _generate_layout() -> void:
	room_positions = [Vector2i.ZERO]
	var forward := Vector2i.RIGHT
	if randomize_layout:
		forward = DIRECTIONS[layout_rng.randi_range(0, DIRECTIONS.size() - 1)]
	for index in range(1,last_room()+1):
		var size: Vector2i = ROOM_SIZES[room_type(index)]
		var start := shop_room() if index > shop_room() else 0
		var options: Array[Vector2i] = []
		var straight := not randomize_layout or index == start + 1 or index == shop_room()
		for parent in range(start, index):
			if not randomize_layout and parent != index - 1:
				continue
			var base := footprint(parent)
			for direction in DIRECTIONS:
				if straight and direction != forward:
					continue
				if neighbor(parent,direction) >= 0:
					continue
				var horizontal := direction.x != 0
				var axis := Vector2i.RIGHT if horizontal else Vector2i.DOWN
				var tangent := Vector2i.DOWN if horizontal else Vector2i.RIGHT
				var anchor := base.position + (base.size * axis if direction == axis else -size * axis)
				var first := 1 - (size.y if horizontal else size.x)
				var end := base.size.y if horizontal else base.size.x
				for offset in range(first,end):
					if not randomize_layout and offset != 0:
						continue
					var point := anchor + tangent * offset
					var candidate := Rect2i(point,size)
					if index == shop_room() and not _beyond(candidate,forward,0,index):
						continue
					if not _beyond(candidate,forward,start,start+1):
						continue
					if _fits(candidate,parent):
						options.append(point)
		room_positions.append(options[layout_rng.randi_range(0,options.size()-1)] if randomize_layout else options[0])


# The shop separates two half planes so no branch can bypass it.
func _beyond(rect: Rect2i, direction: Vector2i, start: int, end: int) -> bool:
	for i in range(start,end):
		var other := footprint(i)
		if direction == Vector2i.RIGHT and rect.position.x < other.end.x:
			return false
		if direction == Vector2i.LEFT and rect.end.x > other.position.x:
			return false
		if direction == Vector2i.DOWN and rect.position.y < other.end.y:
			return false
		if direction == Vector2i.UP and rect.end.y > other.position.y:
			return false
	return true


func _fits(candidate: Rect2i, parent: int) -> bool:
	for j in room_positions.size():
		var other := footprint(j)
		if candidate.intersects(other) or (j != parent and contact(candidate,other) != Vector2i.ZERO):
			return false
	return true


func unlocked(target: int) -> bool:
	if target != shop_room() and target != last_room():
		return true
	for i in range(1, target):
		if i != shop_room() and i not in cleared:
			return false
	for bag in bags:
		if bag.room < target and not bag.opened and bag.weapon > 0:
			return false
	for drop in loot:
		if drop.room < target and drop.id > 0:
			return false
	return true


func _has_exit(direction: Vector2i) -> bool:
	var target := neighbor(room,direction)
	return target >= 0 and unlocked(target)


func _setup_door_collisions() -> void:
	# Keep the original full wall as the closed doorway, with permanent
	# collision segments on either side of the entrance.
	for direction in DIRECTIONS:
		var wall: CollisionShape2D = walls.get_node(WALL_NAMES[direction])
		var original := wall.shape as RectangleShape2D
		var side_wall := direction.x != 0
		var half_span := original.size.y * 0.5 if side_wall else original.size.x * 0.5
		var tangent := Vector2.DOWN if side_wall else Vector2.RIGHT
		var opening := door_centers[direction].dot(tangent)
		for sign_value in [-1, 1]:
			var segment_length: float = half_span - DOOR_HALF - sign_value * opening
			var segment := CollisionShape2D.new()
			var shape := RectangleShape2D.new()
			shape.size = Vector2(original.size.x, segment_length) if side_wall else Vector2(segment_length, original.size.y)
			segment.shape = shape
			var offset: Vector2 = tangent * (opening + sign_value * (DOOR_HALF + segment_length * 0.5))
			segment.position = wall.position + offset
			walls.add_child(segment)


func _setup_toaster_walls() -> void:
	# Copy the completed doorway segments onto the flail's own physics layer.
	toaster_walls = StaticBody2D.new()
	toaster_walls.name = "ToasterWalls"
	toaster_walls.collision_layer = 8
	toaster_walls.collision_mask = 0
	toaster_walls.transform = walls.transform
	normal_room.add_child(toaster_walls)
	for wall in walls.get_children():
		if wall is CollisionShape2D:
			var copy := wall.duplicate() as CollisionShape2D
			if absf(copy.position.y) > half_size.y:
				copy.position.y += signf(copy.position.y) * toaster_wall_margin
			toaster_walls.add_child(copy)


func _update_exits() -> void:
	for direction in DIRECTIONS:
		var has_door := neighbor(room, direction) >= 0
		var connected := _has_exit(direction)
		var open := connected and remaining == 0
		var blocker: Node2D = door_blocks[direction]
		blocker.visible = not has_door
		if utensil_doors.has(direction) and (not is_instance_valid(utensil_doors[direction]) or utensil_doors[direction].get_parent() != self or not has_door):
			if is_instance_valid(utensil_doors[direction]):
				utensil_doors[direction].hide()
				utensil_doors[direction].queue_free()
			utensil_doors.erase(direction)
		if has_door and not utensil_doors.has(direction):
			var door := UtensilDoor.new()
			door.name = "UtensilDoor_" + WALL_NAMES[direction]
			door.position = door_centers[direction]
			door.flight_direction = Vector2(direction).orthogonal()
			door.door_direction = direction
			# 新房间的门从打开状态插入，已连通的空房保持打开。
			door.openness = 1.0
			# 挂在 Rooms 节点下，和玩家/敌人一起按 Y 排序遮挡。
			add_child(door)
			utensil_doors[direction] = door
		if has_door:
			var target := neighbor(room, direction)
			var aura_color := Color.TRANSPARENT

			if not unlocked(target):
				aura_color = Color("#a052ed")
			elif target == last_room():
				aura_color = Color("#ed4040")
			elif target == shop_room():
				aura_color = Color("#edbd40")

			utensil_doors[direction].position = door_centers[direction]
			utensil_doors[direction].set_aura(aura_color)
			utensil_doors[direction].set_open(open)
		var obstacle: StaticBody2D = blocker_projectile_bodies[direction]
		obstacle.set_deferred("collision_layer", 0 if has_door else 4)
		var wall: CollisionShape2D = walls.get_node(WALL_NAMES[direction])
		wall.set_deferred("disabled", open)
		toaster_walls.get_node(WALL_NAMES[direction]).set_deferred("disabled", open)
	floor_art.queue_redraw()


func _setup_projectile_obstacles() -> void:
	_create_projectile_obstacle(normal_room.get_node("up"))
	_create_projectile_obstacle(normal_room.get_node("down"))
	for group in normal_room.get_node("block").get_children():
		var body := _create_projectile_obstacle(group)
		var direction = door_blocks.find_key(group)
		if direction != null:
			blocker_projectile_bodies[direction] = body


func _setup_scenery_shadows() -> void:
	var material := ShaderMaterial.new()
	material.shader = preload("res://main_scene/scenery_shadow.gdshader")
	material.set_shader_parameter("opacity", scenery_shadow_opacity)
	material.set_shader_parameter("softness", scenery_shadow_softness)
	for group_name in ["up", "down", "block"]:
		for child in normal_room.get_node(group_name).find_children("*", "Sprite2D", true, false):
			var object := child as Sprite2D
			if object.texture == null:
				continue
			var shadow := Sprite2D.new()
			shadow.name = "GroundShadow"
			shadow.texture = object.texture
			shadow.centered = object.centered
			shadow.offset = object.offset
			shadow.flip_h = object.flip_h
			shadow.flip_v = object.flip_v
			shadow.material = material
			shadow.z_as_relative = false
			shadow.z_index = -4
			shadow.position = scenery_shadow_offset
			object.add_child(shadow)


func _create_projectile_obstacle(group: Node2D) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.collision_layer = 4
	body.collision_mask = 0
	normal_room.add_child(body)
	for child in group.find_children("*", "Sprite2D", true, false):
		var sprite := child as Sprite2D
		if sprite.texture == null:
			continue
		var polygons := _get_texture_outlines(sprite.texture)
		var rect := sprite.get_rect()
		for outline in polygons:
			var points := PackedVector2Array()
			for point in outline:
				var local_point := Vector2(point)
				if sprite.flip_h:
					local_point.x = rect.size.x - local_point.x
				if sprite.flip_v:
					local_point.y = rect.size.y - local_point.y
				points.append(body.to_local(sprite.to_global(rect.position + local_point)))
			var collision := CollisionPolygon2D.new()
			collision.polygon = points
			body.add_child(collision)
	return body


func _get_texture_outlines(texture: Texture2D) -> Array:
	if not texture_outlines.has(texture):
		var image := texture.get_image()
		if image == null or image.is_empty():
			return []
		if image.is_compressed() and image.decompress() != OK:
			return []
		var bitmap := BitMap.new()
		bitmap.create_from_image_alpha(image, 0.4)
		var bounds := Rect2i(Vector2i.ZERO, image.get_size())
		var outlines: Array = []
		for polygon in bitmap.opaque_to_polygons(bounds, 5.0):
			if projectile_outline_inset > 0:
				outlines.append_array(Geometry2D.offset_polygon(polygon, -float(projectile_outline_inset), Geometry2D.JOIN_ROUND))
			else:
				outlines.append(polygon)
		texture_outlines[texture] = outlines
	return texture_outlines[texture]


func _travel(direction: Vector2i) -> void:
	GameAudio.play_sound("切换房间")
	transitioning = true
	get_tree().paused = true
	var fade := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	fade.tween_property(black, "color:a", 1.0, fade_out)
	fade.tween_callback(_enter_with_intro.bind(direction))
	fade.tween_interval(blackout)
	fade.tween_property(black, "color:a", 0.0, fade_in)
	await fade.finished
	if boss_intro.playing:
		await boss_intro.finished
	get_tree().paused = false
	transitioning = false


func _enter_with_intro(direction: Vector2i) -> void:
	_enter(direction)
	# 首次进入 Boss 房时在过场黑底期间启动参战闪屏，黑场淡出后直接露出演出。
	if room == last_room() and not boss_intro_played:
		boss_intro_played = true
		boss_intro.play()


func _exit_tree() -> void:
	get_tree().paused = false


func toast_landing_point(point: Vector2) -> Vector2:
	var limit := half_size - Vector2(120, 145)
	return point.clamp(-limit, limit)


func _enter(direction: Vector2i, spawn_position := Vector2.ZERO) -> void:
	if is_instance_valid(player.loose_toast):
		player.loose_toast.queue_free()
		player.loose_toast = null
	for child in get_children():
		if child is Bullet or child.is_in_group(&"pepper_cloud") or child.is_in_group(&"fading_toast"):
			child.queue_free()
	if direction != Vector2i.ZERO:
		room = neighbor(room,direction)
	if room == last_room():
		BackgroundMusic.play_boss_music()
	elif room == shop_room():
		BackgroundMusic.play_shop_music()
	else:
		BackgroundMusic.play_gameplay_music()
	_select_shell()
	if direction != Vector2i.ZERO:
		var inset := horizontal_entry if direction.x != 0 else vertical_entry
		player.position = door_centers[-direction] + Vector2(direction) * inset
	else:
		player.position = toast_landing_point(spawn_position)
	player.velocity = Vector2.ZERO
	player.reset_physics_interpolation()
	camera.position = _camera_target()
	camera.reset_physics_interpolation()
	camera.force_update_scroll()
	player.knockback_velocity = Vector2.ZERO
	nearby = {}
	floor_tutorial.visible = room == 0
	$Shop.visible = room == shop_room()
	if $Shop.visible:
		$Shop.welcome(room not in visited)
	tip_mouse.visible = tip_mouse_landed and tip_mouse_room == room
	if tip_mouse.visible:
		# 气泡只在老鼠第一次落地时出现，返回房间后不再重新弹出。
		tip_mouse.reset_bubble()
	if room not in visited:
		visited.append(room)
	for bag in bags:
		bag.node.visible = bag.room == room
		bag.body.set_deferred("collision_layer", 1 if bag.room == room else 0)
	for drop in loot:
		drop.node.visible = drop.room == room
	if room != 0 and room != shop_room() and room not in cleared:
		var data := current_encounter()
		for i in data.enemies.size():
			var pos := data.positions[i] if i < data.positions.size() else Vector2.RIGHT.rotated(i * 2.4) * 360
			var enemy := spawn_enemy(data.enemies[i], pos)
			if i == data.food_index:
				enemy.health = enemy.max_health * food_health_ratio
				enemy.move_speed = food_move_speed
		if remaining == 0:
			_complete()
		else:
			GameAudio.play_sound("战斗开始")
	_update_exits()


func current_encounter() -> Encounter:
	return encounter_at(room)


func spawn_enemy(scene: PackedScene, pos: Vector2) -> Node2D:
	var enemy: Node2D = scene.instantiate()
	if pos.distance_to(player.position) < spawn_clearance:
		pos = player.position + player.position.direction_to(Vector2.ZERO) * spawn_clearance
		if pos == player.position:
			pos += Vector2.RIGHT * spawn_clearance
	enemy.position = toast_landing_point(pos)
	add_child(enemy)
	spawned.append(enemy)
	remaining = spawned.size()
	enemy.tree_exiting.connect(_enemy_gone.bind(enemy), CONNECT_ONE_SHOT)
	_update_exits()
	return enemy


func current_heart_chance() -> float:
	if heart_chance <= 0.0 or player.health <= 0:
		return 0.0
	var ratio := float(player.health) / maxi(1, player.max_health)
	var missing := clampf((1.0 - ratio) / (1.0 - low_health_ratio), 0.0, 1.0)
	return lerpf(heart_chance, maxf(heart_chance, low_health_heart_chance), pow(missing, heart_chance_exponent))


func _enemy_gone(enemy: Node2D) -> void:
	if not is_inside_tree() or enemy not in spawned or get_tree().current_scene != self:
		return
	spawned.erase(enemy)
	remaining = spawned.size()
	if randf() < coin_chance:
		_drop(-1, enemy.position)
	if randf() < current_heart_chance():
		_drop(-2, enemy.position + Vector2(80, 0))
	if remaining == 0:
		_complete()


func _complete() -> void:
	_update_exits()
	if room == 0 or room in cleared or room == shop_room():
		return
	cleared.append(room)
	var data := current_encounter()
	var weapon := -1
	var heart := false
	match data.reward:
		1:
			if not sauces.is_empty():
				weapon = sauces.pop_back()
		2: weapon = 4
		3: heart = true
	if room != last_room():
		_spawn_reward_bag(weapon, heart, data.coins * reward_coin_multiplier)
	else:
		coins += data.coins * reward_coin_multiplier
	GameAudio.play_sound("清空房间")
	_update_exits()
	if room == last_room() and player.health > 0:
		hud.finish(true)


func _spawn_reward_bag(weapon: int, heart: bool, money: int) -> void:
	var sprite := Sprite2D.new()
	sprite.texture = BAG_RARE if weapon > 0 else BAG_NORMAL
	sprite.position = Vector2.ZERO
	sprite.z_index = 2
	loot_root.add_child(sprite)
	var shadow := _add_loot_shadow(sprite, sprite.texture, 0.30)
	var body := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	var capsule := RectangleShape2D.new()
	capsule.size = bag_collision_size
	shape.shape = capsule
	body.add_child(shape)
	sprite.add_child(body)
	body.position = shadow.position
	bags.append({"node": sprite, "body": body, "room": room, "weapon": weapon, "heart": heart, "money": money, "opened": false})


func _add_loot_shadow(parent: Node2D, texture: Texture2D, flatten: float) -> Sprite2D:
	var shadow := LOOT_SHADOW.instantiate() as Sprite2D
	var image := texture.get_image()
	if image.is_compressed():
		image.decompress()
	var used := Rect2(image.get_used_rect())
	shadow.position = Vector2(used.get_center().x - texture.get_width() * 0.5, used.end.y - texture.get_height() * 0.5 - used.size.y * 0.08)
	shadow.offset = Vector2.ZERO
	shadow.scale = Vector2(used.size.x, used.size.y * flatten) / shadow.texture.get_size()
	shadow.modulate.a = loot_shadow_opacity
	parent.add_child(shadow)
	return shadow


func _open_bag(bag: Dictionary) -> void:
	bag.opened = true
	var sprite: Sprite2D = bag.node
	var source := sprite.position
	var origin_room: int = bag.room
	sprite.texture = OPEN_RARE if bag.weapon > 0 else OPEN_NORMAL
	GameAudio.play_sound("宝箱打开")
	var tween := sprite.create_tween()
	tween.tween_method(func(t: float):
		var burst := bag_burst_curve.sample(t) if bag_burst_curve else sin(t * PI) * cos(t * PI * 1.2)
		sprite.scale = Vector2(1.0 + 0.34 * burst, 1.0 - 0.42 * burst)
	, 0.0, 1.0, bag_open_seconds)
	var ids: Array[int] = []
	for i in bag.money:
		ids.append(-1)
	if bag.heart:
		ids.append(-2)
	if bag.weapon > 0:
		ids.append(bag.weapon)
	for i in ids.size():
		var angle := i * 2.39996 + randf_range(-0.25, 0.25)
		var destination := toast_landing_point(source + Vector2.from_angle(angle) * randf_range(fountain_radius * 0.55, fountain_radius))
		_drop(ids[i], source, destination, origin_room, i * 0.035)
	if bag.weapon > 0 and not tip_mouse_used:
		tip_mouse_used = true
		var mouse_index := ids.size()
		var mouse_angle := mouse_index * 2.39996 + randf_range(-0.25, 0.25)
		var mouse_destination := _tip_mouse_landing_point(source + Vector2.from_angle(mouse_angle) * randf_range(fountain_radius * 0.55, fountain_radius))
		_fountain_tip_mouse(source, mouse_destination, origin_room, mouse_index * 0.035)
	_update_exits()


func _fountain_tip_mouse(source: Vector2, destination: Vector2, origin_room: int, delay: float) -> void:
	tip_mouse_room = origin_room
	tip_mouse_landed = false
	tip_mouse.position = source
	tip_mouse.set_flight(0.0, 0.0, 1.0)
	tip_mouse.reset_bubble()
	tip_mouse.visible = false
	var start := source
	var tween := tip_mouse.create_tween()
	tween.tween_interval(delay)
	tween.tween_callback(func():
		tip_mouse.visible = tip_mouse_room == room
	)
	tween.tween_method(func(t: float):
		tip_mouse.position = start.lerp(destination, t)
		var arc := 4.0 * t * (1.0 - t)
		tip_mouse.set_flight(arc * fountain_height, sin(t * TAU) * 0.35, 1.0 - 0.55 * arc)
	, 0.0, 1.0, fountain_seconds * randf_range(0.8, 1.2))
	tween.tween_callback(func():
		tip_mouse.set_flight(0.0, 0.0, 1.0)
		tip_mouse_landed = true
		if tip_mouse_room == room:
			tip_mouse.begin_tip()
	)


func _tip_mouse_landing_point(point: Vector2) -> Vector2:
	# 给老鼠头顶的对白框留出空间，避免跑出房间。
	var limit := (half_size - Vector2(360, 340)).max(Vector2.ZERO)
	return point.clamp(-limit, limit)


func _drop(id: int, pos: Vector2, destination := Vector2.INF, origin_room := -1, delay := 0.0) -> void:
	var node := Node2D.new()
	node.position = toast_landing_point(pos)
	node.z_index = 2
	var sprite := Sprite2D.new()
	sprite.texture = CHEESE if id == -1 else HEART if id == -2 else catalog[id].icon
	node.add_child(sprite)
	var shadow := _add_loot_shadow(node, sprite.texture, 0.28)
	loot_root.add_child(node)
	var drop := {"node": node, "id": id, "room": room if origin_room < 0 else origin_room, "landed": destination == Vector2.INF, "value": coin_value if destination == Vector2.INF else 1}
	loot.append(drop)
	if destination == Vector2.INF:
		GameAudio.play_sound({-1:"金币掉落", -2:"爱心掉落"}.get(id, "武器掉落"), "", 50)
		return
	node.hide()
	var start := node.position
	var tween := node.create_tween()
	tween.tween_interval(delay)
	tween.tween_callback(func():
		node.visible = drop.room == room
		GameAudio.play_sound({-1:"金币掉落", -2:"爱心掉落"}.get(id, "武器掉落"), "", 50)
	)
	tween.tween_method(func(t: float):
		node.position = start.lerp(destination, t)
		sprite.position.y = -4.0 * t * (1.0 - t) * fountain_height
		sprite.rotation = sin(t * TAU) * 0.35
		shadow.modulate.a = loot_shadow_opacity * (1.0 - 0.55 * 4.0 * t * (1.0 - t))
	, 0.0, 1.0, fountain_seconds * randf_range(0.8, 1.2))
	tween.tween_callback(func(): drop.landed = true)


func _collect(delta: float) -> void:
	for bag in bags:
		if bag.room == room and not bag.opened:
			var sprite: Sprite2D = bag.node
			if Rect2(sprite.position - sprite.texture.get_size() * 0.5, sprite.texture.get_size()).grow(collect_distance * 0.5).has_point(player.position):
				_open_bag(bag)
	for drop in loot.duplicate():
		if drop.room != room or not drop.landed:
			continue
		var node: Node2D = drop.node
		var sprite: Sprite2D = node.get_child(0)
		var dist := node.position.distance_to(player.position)
		if drop.id > 0:
			if Rect2(node.position - sprite.texture.get_size() * 0.5, sprite.texture.get_size()).grow(collect_distance * 0.5).has_point(player.position):
				player.obtain(drop.id)
				_take(drop)
				_update_exits()
			continue
		if drop.id == -2 and player.health >= player.max_health:
			continue
		if dist <= magnet_distance:
			node.position = node.position.move_toward(player.position, magnet_speed * delta)
		if dist <= collect_distance:
			if drop.id == -1:
				coins += drop.value
			else:
				heal()
			_take(drop)
	if room == shop_room() and remaining == 0:
		$Shop.collect_touched_goods()

func _take(drop: Dictionary) -> void:
	loot.erase(drop)
	drop.node.queue_free()
	GameAudio.play_sound({-1:"拾取金币", -2:"拾取爱心"}.get(drop.id, "拾取武器"), "拾取物品")


func heal() -> void:
	player.health = mini(player.max_health, player.health + heal_amount)


func price(id: int) -> int:
	return heal_price if id == -2 else maxi(0, catalog[id].price)


func reserve() -> int:
	var cost := 0
	for id in [5,6,7]:
		if id not in player.inventory:
			cost += price(id)
	return cost


func can_buy(id: int) -> bool:
	if coins < price(id) or id in player.inventory:
		return false
	if id == -2:
		return player.health < player.max_health and coins >= reserve() + heal_price
	if id == 6:
		for sauce in [1,2,3]:
			if sauce not in player.inventory:
				return false
	return true


func buy(id: int) -> void:
	if not can_buy(id):
		return
	coins -= price(id)
	if id == -2:
		heal()
	else:
		player.obtain(id)
		if id == 6:
			for sauce in [1,2,3]:
				player.inventory.erase(sauce)
		if id == 7:
			player.inventory.erase(0)
	GameAudio.play_sound({-2:"购买回血", 6:"合成加特林", 7:"升级菜刀"}.get(id, "购买成功"), "购买成功")


func jump(index: int) -> void:
	for enemy in spawned:
		enemy.queue_free()
	spawned.clear()
	remaining = 0
	room = index
	_enter(Vector2i.ZERO)
