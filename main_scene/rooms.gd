extends Node2D

const Bullet = preload("res://combat/bullet.gd")
const Slime = preload("res://enemy/slime.tscn")
const Mint = preload("res://enemy/mint_slime.tscn")
const Machine = preload("res://enemy/gumball_machine.tscn")
const Burger = preload("res://enemy/burger.tscn")
const Encounter = preload("res://main_scene/encounter.gd")
const WeaponInfo = preload("res://main_scene/weapon_info.gd")
const HEART = preload("res://asset/frame/heart_01.png")
const HALF := Vector2(1160, 600)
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
@export var first_floor: Array[Encounter]
@export var second_floor: Array[Encounter]
@export var final_encounter: Encounter
@export var catalog: Array[WeaponInfo]
## 0 每局随机，其余值固定房间布局和酱料顺序。
@export var map_seed := 0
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
@export_range(0, 1, 0.01) var coin_chance := 0.55
@export_range(0, 1, 0.01) var heart_chance := 0.12
@export_range(1, 50) var coin_value := 1
@export_range(1, 20) var heal_amount := 1
@export_range(0, 100) var heal_price := 3
@export_range(50, 500) var interact_distance := 175.0
@export_range(50, 500) var magnet_distance := 210.0
@export_range(10, 2000) var magnet_speed := 850.0
@export_range(10, 150) var collect_distance := 70.0
@export_range(30, 160) var loot_size := 90.0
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
@onready var normal_room: Node2D = $NormalRoom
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


var stage := 1
var coins := 0
var layout_rng := RandomNumberGenerator.new()
var run_seed: int
var encounters: Array[Encounter]
var sauces: Array[int] = []
var loot_root := Node2D.new()
var loot: Array[Dictionary] = []
var nearby: Dictionary = {}
var visited: Array[int] = []
@onready var hud = $RunHUD


func _ready() -> void:
	BackgroundMusic.play_gameplay_music()
	floor_art.draw.connect(_draw_floor)
	_setup_door_collisions()
	_setup_toaster_walls()
	_setup_projectile_obstacles()
	_setup_scenery_shadows()
	player.died.connect(hud.finish.bind(false))
	run_seed = map_seed if map_seed != 0 else randi()
	add_child(loot_root)
	begin_stage(1)


func begin_stage(number: int) -> void:
	stage = number
	layout_rng.seed = run_seed + stage
	encounters = first_floor if stage == 1 else second_floor
	for node in loot_root.get_children():
		node.queue_free()
	loot.clear()
	cleared.clear()
	visited.clear()
	room = 0
	sauces = [1, 2, 3]
	for i in range(2, 0, -1):
		var j := layout_rng.randi_range(0, i)
		var temp := sauces[i]
		sauces[i] = sauces[j]
		sauces[j] = temp
	_generate_layout()
	_enter(Vector2i.ZERO)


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
		var edge := HALF.x if direction.x != 0 else HALF.y
		if player.position.dot(axis) >= edge - door_trigger_inset and absf(player.position.dot(axis.orthogonal())) <= DOOR_HALF and movement.dot(axis) > 0.0:
			_travel(direction)
			return


func _generate_layout() -> void:
	room_positions = [Vector2i.ZERO]
	while room_positions.size() < encounters.size() + 2:
		var candidates: Array[Vector2i] = []
		for cell in room_positions:
			for direction in DIRECTIONS:
				var point := cell + direction
				if point in room_positions:
					continue
				var links := 0
				for d in DIRECTIONS:
					if point + d in room_positions:
						links += 1
				if links == 1:
					candidates.append(point)
		var index := layout_rng.randi_range(0, candidates.size() - 1)
		room_positions.append(candidates[index] if randomize_layout else Vector2i.RIGHT * room_positions.size())


func last_room() -> int:
	return encounters.size() + 1


func unlocked() -> bool:
	for i in range(1, last_room()):
		if i not in cleared:
			return false
	for drop in loot:
		if drop.id > 0:
			return false
	return true


func _has_exit(direction: Vector2i) -> bool:
	var target := room_positions.find(room_positions[room] + direction)
	return target >= 0 and (target != last_room() or unlocked())


func _setup_door_collisions() -> void:
	# Keep the original full wall as the closed doorway, with permanent
	# collision segments on either side of the entrance.
	for direction in DIRECTIONS:
		var wall: CollisionShape2D = walls.get_node(WALL_NAMES[direction])
		var original := wall.shape as RectangleShape2D
		var side_wall := direction.x != 0
		var half_span := original.size.y * 0.5 if side_wall else original.size.x * 0.5
		var segment_length := half_span - DOOR_HALF
		for sign_value in [-1, 1]:
			var segment := CollisionShape2D.new()
			var shape := RectangleShape2D.new()
			shape.size = Vector2(original.size.x, segment_length) if side_wall else Vector2(segment_length, original.size.y)
			segment.shape = shape
			var offset: Vector2 = Vector2(direction).orthogonal() * (DOOR_HALF + segment_length * 0.5) * sign_value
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
			if absf(copy.position.y) > HALF.y:
				copy.position.y += signf(copy.position.y) * toaster_wall_margin
			toaster_walls.add_child(copy)


func _update_exits() -> void:
	for direction in DIRECTIONS:
		var connected := _has_exit(direction)
		var blocker: Node2D = normal_room.get_node("block/" + BLOCK_NAMES[direction])
		blocker.visible = not connected
		var obstacle: StaticBody2D = blocker_projectile_bodies[direction]
		obstacle.set_deferred("collision_layer", 0 if connected else 4)
		var wall: CollisionShape2D = walls.get_node(WALL_NAMES[direction])
		wall.set_deferred("disabled", connected and remaining == 0)
		toaster_walls.get_node(WALL_NAMES[direction]).set_deferred("disabled", connected and remaining == 0)
	floor_art.queue_redraw()


func _setup_projectile_obstacles() -> void:
	_create_projectile_obstacle(normal_room.get_node("up"))
	_create_projectile_obstacle(normal_room.get_node("down"))
	for direction in DIRECTIONS:
		var group: Node2D = normal_room.get_node("block/" + BLOCK_NAMES[direction])
		blocker_projectile_bodies[direction] = _create_projectile_obstacle(group)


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


func _travel(direction: Vector2i, descend := false) -> void:
	transitioning = true
	get_tree().paused = true
	var fade := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	fade.tween_property(black, "color:a", 1.0, fade_out)
	fade.tween_callback(begin_stage.bind(2) if descend else _enter.bind(direction))
	fade.tween_interval(blackout)
	fade.tween_property(black, "color:a", 0.0, fade_in)
	await fade.finished
	get_tree().paused = false
	transitioning = false


func _exit_tree() -> void:
	get_tree().paused = false


func toast_landing_point(point: Vector2) -> Vector2:
	var limit := HALF - Vector2(120, 145)
	return point.clamp(-limit, limit)


func _enter(direction: Vector2i) -> void:
	if is_instance_valid(player.loose_toast):
		player.loose_toast.queue_free()
		player.loose_toast = null
	for child in get_children():
		if child is Bullet or child.is_in_group(&"pepper_cloud") or child.is_in_group(&"fading_toast"):
			child.queue_free()
	if direction != Vector2i.ZERO:
		room = room_positions.find(room_positions[room] + direction)
		var inset := HALF.x - horizontal_entry if direction.x != 0 else HALF.y - vertical_entry
		player.position = -Vector2(direction) * inset
	else:
		player.position = Vector2.ZERO
	player.velocity = Vector2.ZERO
	player.reset_physics_interpolation()
	player.knockback_velocity = Vector2.ZERO
	nearby = {}
	if room not in visited:
		visited.append(room)
	for drop in loot:
		drop.node.visible = drop.room == room
	if room != 0 and not (room == last_room() and stage == 1) and room not in cleared:
		var data := current_encounter()
		for i in data.enemies.size():
			var pos := data.positions[i] if i < data.positions.size() else Vector2.RIGHT.rotated(i * 2.4) * 360
			var enemy := spawn_enemy(data.enemies[i], pos)
			if i == data.food_index:
				enemy.health = enemy.max_health * food_health_ratio
				enemy.move_speed = food_move_speed
		if remaining == 0:
			_complete()
	_update_exits()


func current_encounter() -> Encounter:
	return final_encounter if room == last_room() else encounters[room - 1]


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


func _enemy_gone(enemy: Node2D) -> void:
	if not is_inside_tree() or enemy not in spawned or get_tree().current_scene != self:
		return
	spawned.erase(enemy)
	remaining = spawned.size()
	if randf() < coin_chance:
		_drop(-1, enemy.position)
	if randf() < heart_chance:
		_drop(-2, enemy.position + Vector2(80, 0))
	if remaining == 0:
		_complete()


func _complete() -> void:
	_update_exits()
	if room == 0 or room in cleared or (stage == 1 and room == last_room()):
		return
	cleared.append(room)
	var data := current_encounter()
	coins += data.coins
	match data.reward:
		1:
			if not sauces.is_empty():
				_drop(sauces.pop_back(), Vector2.ZERO)
		2: _drop(4, Vector2.ZERO)
		3: _drop(-2, Vector2.ZERO)
	GameAudio.play_sound("clear")
	_update_exits()
	if room == last_room() and player.health > 0:
		hud.finish(true)


func _drop(id: int, pos: Vector2) -> void:
	var node := Node2D.new()
	node.position = toast_landing_point(pos)
	node.z_index = 2
	node.draw.connect(_draw_item.bind(node, id))
	loot_root.add_child(node)
	loot.append({"node":node, "id":id, "room":room})


func _draw_item(node: Node2D, id: int) -> void:
	var size := loot_size
	if id == -1:
		node.draw_circle(Vector2.ZERO, size * 0.29, Color("85432a"))
		node.draw_circle(Vector2.ZERO, size * 0.24, Color("ffbf41"))
		node.draw_line(Vector2(0,-10), Vector2(0,10), Color("fff2a2"), 7)
	else:
		node.draw_circle(Vector2.ZERO, size * 0.64, Color("fff1ca99"))
		hud.icon(node, HEART if id == -2 else catalog[id].icon, Vector2.ZERO, size)


func _collect(delta: float) -> void:
	nearby = {}
	var best := interact_distance
	for drop in loot.duplicate():
		if drop.room != room:
			continue
		var node: Node2D = drop.node
		var dist := node.position.distance_to(player.position)
		if drop.id > 0:
			if dist <= best:
				best = dist
				nearby = drop
			continue
		if drop.id == -2 and player.health >= player.max_health:
			continue
		if dist <= magnet_distance:
			node.position = node.position.move_toward(player.position, magnet_speed * delta)
		if dist <= collect_distance:
			if drop.id == -1:
				coins += coin_value
			else:
				heal()
			_take(drop)
	if Input.is_action_just_pressed("interact"):
		if nearby:
			player.obtain(nearby.id)
			_take(nearby)
			nearby = {}
			_update_exits()
		elif room == last_room() and stage == 1 and remaining == 0:
			hud.shop()


func _take(drop: Dictionary) -> void:
	loot.erase(drop)
	drop.node.queue_free()
	GameAudio.play_sound("pickup")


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
	GameAudio.play_sound("buy")


func jump(number: int, index: int) -> void:
	for enemy in spawned:
		enemy.queue_free()
	spawned.clear()
	remaining = 0
	if stage != number:
		begin_stage(number)
	room = index
	_enter(Vector2i.ZERO)


func _draw_floor() -> void:
	for direction in DIRECTIONS:
		if not _has_exit(direction):
			continue
		var axis := Vector2(direction)
		var edge := HALF.x if direction.x != 0 else HALF.y
		var center := axis * (edge - 30.0)
		if remaining > 0:
			floor_art.draw_line(center + Vector2(-28, -28), center + Vector2(28, 28), Color("a96863"), 8, true)
			floor_art.draw_line(center + Vector2(-28, 28), center + Vector2(28, -28), Color("a96863"), 8, true)
		else:
			var tip := center + axis * 32.0
			for offset in [-50, 50]:
				floor_art.draw_line(tip, tip - axis * 52.0 + axis.orthogonal() * offset, Color("81594b"), 12, true)
