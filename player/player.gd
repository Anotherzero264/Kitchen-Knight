extends CharacterBody2D

@export var move_speed: float = 300.0
@export var max_health: int = 5
@export var hurt_invulnerability_seconds: float = 0.5
@export_range(1.0, 8000.0, 1.0) var knockback_deceleration := 4200.0
@export_range(0.0, 2000.0, 10.0) var minimum_hurt_knockback_speed := 1000.0
@export var hurt_texture: Texture2D = preload("res://asset/character/major/main_02.png")

const WalkWobble = preload("res://player/walk_wobble.gd")
const WeaponStatus = preload("res://combat/weapon_status.gd")
const Knife = preload("res://player/knife.gd")
const KNIFE_SCENE := preload("res://weapon/knife.tscn")
const GUN_SCENES: Array[PackedScene] = [
	preload("res://weapon/gun.tscn"),
	preload("res://weapon/mustard_gun.tscn"),
	preload("res://weapon/mayonnaise_gun.tscn"),
	preload("res://weapon/pepper.tscn"),
	preload("res://weapon/toaster_flail.tscn"),
	preload("res://weapon/sauce_gatling.tscn"),
]

@onready var walk_wobble: WalkWobble = $WalkWobble
@onready var sprite: Sprite2D = $FootPivot/Sprite2D
@onready var rest_texture: Texture2D = sprite.texture
@onready var body_collision: CollisionShape2D = $CollisionShape2D
@onready var health: int = max_health
@onready var weapon_point: Marker2D = $weapon_point
@onready var ground_shadow: Sprite2D = $GroundShadow
@onready var shadow_rest_x := ground_shadow.position.x
@onready var shadow_offset_x := ground_shadow.offset.x
@onready var knife: Knife = get_node_or_null("Knife") as Knife
@onready var knife_rest_position: Vector2 = knife.position if knife != null else Vector2.ZERO

signal died
@export_group("Inventory")
@export_range(1, 10) var heated_damage := 2
@export_range(0, 10) var heated_burn := 1
@export_range(0.1, 10.0) var heated_seconds := 2.0
var inventory: Array[int] = [0]
var equipped := -1
var weapons := {}
var invincible := false
var gun: Node2D
var loose_toast: Node2D
var gun_index := 0
var hurt_invulnerability_remaining := 0.0
var enemy_collision_exceptions: Array[PhysicsBody2D] = []
var knockback_velocity := Vector2.ZERO
var weapon_status := WeaponStatus.new()
var in_sauce := false
const ATTACK_SOUNDS := ["菜刀挥砍", "番茄酱发射", "芥末酱发射", "蛋黄酱发射", "撒胡椒粉", "面包机起甩", "加特林射击", "升级菜刀挥砍"]


func _ready() -> void:
	equip(0)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo() or health <= 0:
		return
	var previous := equipped
	if event.is_action_pressed("equip_knife"):
		equip(7 if 7 in inventory else 0)
	elif event.is_action_pressed("next_weapon") or event.is_action_pressed("equip_ketchup_gun"):
		cycle(1)
	elif event.is_action_pressed("previous_weapon"):
		cycle(-1)
	else:
		return
	if previous != equipped:
		GameAudio.play_sound("切换武器")
	get_viewport().set_input_as_handled()


func cycle(step: int) -> void:
	equip(inventory[posmod(inventory.find(equipped) + step, inventory.size())])


func obtain(id: int) -> void:
	if id not in inventory:
		inventory.append(id)
	equip(id)


func equip(id: int) -> void:
	if id == equipped or id not in inventory:
		return
	if weapons.has(equipped):
		var old: Node2D = weapons[equipped]
		old.hide()
		old.process_mode = Node.PROCESS_MODE_DISABLED
	equipped = id
	knife = null
	gun = null
	if not weapons.has(id):
		var scene := KNIFE_SCENE if id in [0, 7] else GUN_SCENES[id - 1]
		var item := scene.instantiate() as Node2D
		item.position = weapon_point.position
		add_child(item)
		weapons[id] = item
		if item is Knife:
			item.swing_started.connect(walk_wobble.play_attack)
			item.swing_started.connect(func(_duration): GameAudio.play_sound(ATTACK_SOUNDS[id], "武器攻击"))
			item.hitbox.enemy_hit.connect(func(_enemy, _offset):
				GameAudio.play_sound("升级菜刀命中" if id == 7 else "菜刀命中", "", 50)
			)
			if id == 7:
				item.knife_sprite.texture = preload("res://asset/weapon/knife_hand_heated.png")
				var effect: WeaponHit = item.hitbox.hit_effect.duplicate()
				effect.damage = heated_damage
				effect.burn_damage_per_second = heated_burn
				effect.burn_seconds = heated_seconds
				item.hitbox.hit_effect = effect
		else:
			item.connect(&"shot_fired", walk_wobble.play_attack_with_offset)
			item.connect(&"shot_fired", func(_duration, _offset): GameAudio.play_sound(ATTACK_SOUNDS[id], "武器攻击"))
	var active: Node2D = weapons[id]
	active.process_mode = Node.PROCESS_MODE_INHERIT
	active.visible = id != 5
	if active is Knife:
		knife = active
		knife_rest_position = weapon_point.position
	else:
		gun = active
		gun_index = id - 1


func _advance_stowed(delta: float) -> void:
	for id in weapons:
		if id == equipped:
			continue
		var item = weapons[id]
		if item is Knife:
			if item.swing_remaining > 0.0:
				item.hitbox.end_attack()
				item.recovery_remaining = item.swing_remaining + item.recovery_seconds
				item.swing_remaining = 0.0
			item.recovery_remaining = maxf(0, item.recovery_remaining - delta)
		elif id == 5:
			item.decay_boost(delta)
		elif id == 6:
			item.turns_per_second = move_toward(item.turns_per_second, 0, delta * item.max_turns_per_second / item.spin_down_seconds)
		else:
			item.cooldown = maxf(0, item.cooldown - delta)


func _physics_process(delta: float) -> void:
	_advance_stowed(delta)
	weapon_status.advance(delta)
	if hurt_invulnerability_remaining > 0.0:
		hurt_invulnerability_remaining = maxf(0.0, hurt_invulnerability_remaining - delta)
		_ignore_enemy_collisions()
	if knockback_velocity.is_zero_approx():
		var direction := Input.get_vector(
			"move_left", "move_right", "move_up", "move_down"
		)
		var sauce_slow := 0.0
		for trail in get_tree().get_nodes_in_group(&"fish_sauce_trails"):
			sauce_slow = maxf(sauce_slow, trail.slow_at(ground_shadow.global_position))
		if in_sauce != (sauce_slow > 0.0):
			in_sauce = sauce_slow > 0.0
			GameAudio.play_sound("踩入酱汁" if in_sauce else "离开酱汁", "", 100)
		var slow := maxf(sauce_slow, weapon_status.slow_fraction)
		velocity = direction * move_speed * (1.0 - slow)
	else:
		velocity = knockback_velocity
		knockback_velocity = knockback_velocity.move_toward(Vector2.ZERO, knockback_deceleration * delta)

	move_and_slide()
	_try_restore_body_collision()

	var mouse_offset_x := get_global_mouse_position().x - global_position.x
	if absf(mouse_offset_x) > 2.0:
		sprite.flip_h = mouse_offset_x > 0.0
		var mirror := -1.0 if sprite.flip_h else 1.0
		ground_shadow.flip_h = sprite.flip_h
		ground_shadow.position.x = shadow_rest_x * mirror
		ground_shadow.offset.x = shadow_offset_x * mirror

	var moving := get_real_velocity().length_squared() > 1.0
	var previous_step := floori(walk_wobble.progress * 2)
	walk_wobble.update_motion(delta, moving)
	if moving and knockback_velocity.is_zero_approx() and previous_step != floori(walk_wobble.progress * 2):
		GameAudio.play_sound("玩家脚步")
	if walk_wobble.hurt_remaining <= 0.0 and sprite.texture == hurt_texture:
		sprite.texture = rest_texture
	_update_knife_bob()


func receive_weapon_hit(damage: int, impulse_velocity: Vector2) -> bool:
	if invincible or damage <= 0 or health <= 0 or hurt_invulnerability_remaining > 0.0:
		return false

	health = maxi(0, health - damage)
	hurt_invulnerability_remaining = hurt_invulnerability_seconds
	if hurt_invulnerability_remaining > 0.0:
		_ignore_enemy_collisions.call_deferred()
	knockback_velocity = impulse_velocity
	if not impulse_velocity.is_zero_approx():
		knockback_velocity = impulse_velocity.normalized() * maxf(
			minimum_hurt_knockback_speed, impulse_velocity.length() * 1.35
		)
	walk_wobble.play_hurt()

	if hurt_texture != null:
		sprite.texture = hurt_texture
	GameAudio.play_sound("玩家死亡" if health == 0 else "玩家受伤", "玩家受伤")
	if health == 0:
		process_mode = Node.PROCESS_MODE_DISABLED
		died.emit()
	return true


func _ignore_enemy_collisions() -> void:
	for node in get_tree().get_nodes_in_group(&"enemy"):
		var enemy := node as PhysicsBody2D
		if enemy == null or enemy in enemy_collision_exceptions:
			continue
		add_collision_exception_with(enemy)
		enemy.add_collision_exception_with(self)
		enemy_collision_exceptions.append(enemy)
		enemy.tree_exiting.connect(_on_ignored_enemy_exiting.bind(enemy), CONNECT_ONE_SHOT)


func _on_ignored_enemy_exiting(enemy: PhysicsBody2D) -> void:
	# Clear both physics exceptions before the enemy's body is freed.
	var index := enemy_collision_exceptions.find(enemy)
	if index >= 0:
		remove_collision_exception_with(enemy)
		enemy.remove_collision_exception_with(self)
		enemy_collision_exceptions.remove_at(index)


func _try_restore_body_collision() -> void:
	if enemy_collision_exceptions.is_empty() or hurt_invulnerability_remaining > 0.0:
		return

	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = body_collision.shape
	query.transform = body_collision.global_transform
	query.margin = 12.0
	query.collision_mask = collision_mask
	query.exclude = [get_rid()]
	var overlaps := get_world_2d().direct_space_state.intersect_shape(query, 256)
	var overlapping_bodies: Array[Object] = []
	for result in overlaps:
		overlapping_bodies.append(result["collider"])

	# Freed enemies cannot be passed to erase() on a typed array.
	for i in range(enemy_collision_exceptions.size() - 1, -1, -1):
		var enemy := enemy_collision_exceptions[i]
		if is_instance_valid(enemy):
			if enemy in overlapping_bodies:
				continue
			enemy.tree_exiting.disconnect(_on_ignored_enemy_exiting.bind(enemy))
			remove_collision_exception_with(enemy)
			enemy.remove_collision_exception_with(self)
		enemy_collision_exceptions.remove_at(i)


func receive_weapon_status(effect: WeaponHit) -> void:
	if health > 0:
		if weapon_status.slow_remaining <= 0.0 and effect.slow_fraction > 0.0 and effect.slow_seconds > 0.0:
			GameAudio.play_sound("玩家被减速")
		weapon_status.apply_slow(effect)


func _update_knife_bob() -> void:
	if not is_instance_valid(knife):
		return

	# Jelly Curve compresses at progress 0.15 and 0.65.
	var half_cycle_progress := fposmod(walk_wobble.progress, 0.5)
	var seconds_after_squash := (half_cycle_progress - 0.15) * walk_wobble.jelly_cycle_seconds

	var delay_seconds := 0.03
	var bounce_seconds := 0.08
	var bounce_progress := clampf(
		(seconds_after_squash - delay_seconds) / bounce_seconds, 0.0, 1.0
	)

	var bounce := 1.0 - absf(2.0 * bounce_progress - 1.0)
	knife.position.y = knife_rest_position.y - bounce * 5.0
