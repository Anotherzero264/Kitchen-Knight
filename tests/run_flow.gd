# godot --headless --fixed-fps 60 --script res://tests/run_flow.gd
extends SceneTree

var passed := false

func _watchdog():
	await create_timer(25.0, true).timeout
	if not passed:
		push_error("Run flow timed out")
		quit(1)

func _initialize():
	_watchdog.call_deferred()
	run.call_deferred()

func run():
	var g = load("res://main_scene/rooms.tscn").instantiate()
	root.add_child(g)
	current_scene = g
	await physics_frame
	assert(g.player.inventory == [0])
	var original_layout = g.room_positions.duplicate()
	var types := {}
	for index in range(1,g.last_room()+1):
		if index != g.shop_room():
			types[index] = g.room_type(index)
	var random := RandomNumberGenerator.new()
	random.seed = 27
	for sample in 256:
		for index in types:
			g.encounter_at(index).room_type = random.randi_range(0,3)
		g.randomize_layout = sample % 16 != 0
		g.layout_rng.seed = sample
		g._generate_layout()
		assert(g.room_positions.size() == g.last_room()+1)
		for index in range(1,g.room_positions.size()):
			var parents := 0
			for earlier in index:
				assert(not g.footprint(index).intersects(g.footprint(earlier)))
				var direction = g.contact(g.footprint(index),g.footprint(earlier))
				if direction != Vector2i.ZERO:
					assert(g.neighbor(index,direction) == earlier)
					assert(g.neighbor(earlier,-direction) == index)
					assert(g.shared_cell(index,earlier) + direction == g.shared_cell(earlier,index))
					parents += 1
					assert(index <= g.shop_room() or earlier >= g.shop_room())
			assert(parents == 1)
	for index in types:
		g.encounter_at(index).room_type = types[index]
	# Enter a horizontal room from below its right half, then test the left half.
	g.encounter_at(1).room_type = 1
	g.room_positions.assign([Vector2i.ZERO, Vector2i(-1,-1)])
	for x in [1152, -1152]:
		g.room_positions[1] = Vector2i(-1 if x > 0 else 0,-1)
		g._enter(Vector2i.UP)
		assert(g.door_centers[Vector2i.DOWN] == Vector2(x,600))
		assert(g.player.position == Vector2(x,600-g.vertical_entry))
		assert(g.door_blocks[Vector2i.DOWN].position.x == x)
		for enemy in g.spawned:
			enemy.queue_free()
		g.spawned.clear()
		g.remaining = 0
		g._enter(Vector2i.DOWN)
		assert(g.room == 0 and g.camera.position == g.camera_home)
	g.visited.erase(1)
	g.encounter_at(1).room_type = types[1]
	g.randomize_layout = true
	g.room_positions = original_layout
	g.jump(0)
	# A slime may disappear while the burger is still biting.
	var burger = g.Burger.instantiate()
	var food = g.Slime.instantiate()
	g.add_child(burger)
	g.add_child(food)
	food.health = 1
	burger.food_target = food
	assert(burger._get_chase_target() == food)
	burger.animated_sprite.play(&"bite")
	food.free()
	assert(burger._get_chase_target() == g.player)
	assert(burger.food_target == null)
	burger.free()
	g.coin_chance = 0.0
	var starting_hp = g.player.health
	assert(is_equal_approx(g.current_heart_chance(), g.heart_chance))
	var previous_chance = g.current_heart_chance()
	for hp in range(starting_hp - 1, 0, -1):
		g.player.health = hp
		var chance = g.current_heart_chance()
		assert(chance >= previous_chance and chance <= maxf(g.heart_chance, g.low_health_heart_chance))
		previous_chance = chance
	assert(is_equal_approx(previous_chance, g.low_health_heart_chance))
	g.heart_chance = 0.0
	assert(g.current_heart_chance() == 0.0)
	g.player.health = starting_hp
	g.player.invincible = true
	g.fade_in = 0.02
	g.fade_out = 0.02
	g.blackout = 0.02
	g.player.move_speed = 1200
	g.hud._debug()
	assert(paused)
	g.hud._settings()
	for i in 30:
		await process_frame
	g.hud.settings.close()
	for i in 25:
		await process_frame
	g.hud.resume()
	var d = g.contact(g.footprint(0),g.footprint(1))
	var key = {Vector2i.LEFT:"move_left",Vector2i.RIGHT:"move_right",Vector2i.UP:"move_up",Vector2i.DOWN:"move_down"}[d]
	Input.action_press(key)
	for i in 300:
		await physics_frame
		if g.transitioning:
			break
	Input.action_release(key)
	while g.transitioning:
		await process_frame
	assert(g.room == 1 and g.remaining > 0)
	var forward = g.contact(g.footprint(g.shop_room()),g.footprint(g.shop_room()+1))
	var entrance = g.neighbor(g.shop_room(),-forward)
	var saved_drop
	for i in range(1,g.last_room()+1):
		if i == g.shop_room():
			g.jump(entrance)
			g._drop(-2,Vector2(500,0))
			saved_drop = g.loot.back().node
			assert(g._has_exit(forward))
			await g._travel(forward)
			assert(not paused and g.get_node("Shop").visible and not saved_drop.visible)
		elif i != g.shop_room() + 1:
			g.jump(i)
		await physics_frame
		if i == g.shop_room():
			assert(g.unlocked(i) and g.coins >= g.reserve())
			for id in [1,2,3,4]:
				assert(id in g.player.inventory)
			var shop = g.get_node("Shop")
			g.player.position = Vector2(-900,-400)
			assert(shop.nearest() == 0)
			for id in [5,7,6]:
				g.player.position = shop.stands[id].global_position
				await physics_frame
				await physics_frame
				assert(shop.nearest() == id)
				var balance = g.coins
				await process_frame
				Input.action_press("interact")
				await physics_frame
				await physics_frame
				Input.action_release("interact")
				assert(id in g.player.inventory and g.coins == balance - g.price(id))
				assert(shop.nearest() == 0)
			assert(g.player.inventory.size() == 4)
			for id in [4,5,6,7]:
				assert(id in g.player.inventory)
			g.player.position = shop.stands[-2].global_position
			g.player.health -= 1
			shop.purchase_nearest()
			assert(g.player.health == g.player.max_health - 1 and g.coins == 0)
			g.player.health += 1
			g.coins += g.heal_price
			shop.purchase_nearest()
			assert(g.coins == g.heal_price)
			g.player.health -= 1
			shop.purchase_nearest()
			assert(g.coins == 0 and g.player.health == g.player.max_health)
			var direction = forward
			assert(g._has_exit(direction) and g._has_exit(-direction))
			assert(not g.unlocked(g.last_room()))
			await g._travel(direction)
			assert(g.room == i + 1 and not shop.visible)
			continue
		var travel = g.half_size - g.HALF
		var entry = g.player.position
		for sign_value in [-1,1]:
			g.player.position = g.half_size * sign_value
			assert(g._camera_target() == g.camera_home + travel * sign_value)
		g.player.position = entry
		assert(g.walls.get_node("Right").position.x == g.half_size.x + 60)
		assert(g.walls.get_node("Bottom").position.y == g.half_size.y + 60)
		for e in g.spawned:
			e.receive_weapon_hit(999, Vector2.RIGHT * 200)
		while g.remaining > 0:
			await physics_frame
		await process_frame
		await process_frame
		if g.hud.ended:
			break
		var money = g.coins
		if g.active_type != 0:
			var back = Vector2i.ZERO
			for d2 in g.DIRECTIONS:
				var target = g.neighbor(i,d2)
				if target >= 0 and target < i:
					back = d2
					break
			assert(back != Vector2i.ZERO and g._has_exit(back))
			await g._travel(back)
			assert(g.camera.position == g._camera_target())
			assert(g._has_exit(-back))
			await g._travel(-back)
			assert(g.room == i and g.remaining == 0)
			var inset = g.horizontal_entry if back.x else g.vertical_entry
			assert(g.player.position == g.door_centers[back] - Vector2(back)*inset)
			assert(g.camera.position == g._camera_target())
		if i == g.shop_room()+1:
			await g._travel(-forward)
			assert(not paused and g.room == g.shop_room())
			var shop = g.get_node("Shop")
			g.player.position = shop.stands[5].global_position
			assert(shop.visible and shop.nearest() == 0)
			await g._travel(-forward)
			assert(g.room == entrance and saved_drop.visible and g.remaining == 0)
			assert(g.room_positions == original_layout)
		g.jump(0)
		g.jump(i)
		assert(g.remaining == 0 and money == g.coins)
		g.player.position = Vector2.ZERO
		Input.action_press("interact")
		g._collect(0.01)
		Input.action_release("interact")
		await physics_frame
		Input.action_press("shoot")
		for id in g.player.inventory:
			g.player.equip(id)
			await physics_frame
			await process_frame
		Input.action_release("shoot")
		print(i," ",g.cleared, g.player.inventory)
	assert(g.hud.ended and paused and g.player.health > 0)
	reload_current_scene()
	await process_frame
	await process_frame
	assert(not paused and current_scene.coins == 0)
	current_scene.player.receive_weapon_hit(99,Vector2.ZERO)
	assert(paused and current_scene.hud.ended)
	current_scene.hud._return_menu()
	for i in 65:
		await process_frame
	assert(current_scene.name == "StartMenu" and not paused)
	root.get_node("BackgroundMusic").stop()
	for channel in root.get_node("GameAudio").channels:
		channel.stop()
	# Allow the dummy audio driver to release active playbacks in real time.
	OS.delay_msec(350)
	passed = true
	print("Run flow passed")
	quit()
