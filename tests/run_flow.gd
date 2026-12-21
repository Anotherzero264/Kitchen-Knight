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
	g.heart_chance = 0.0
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
	var d = g.room_positions[1]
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
	for stage in [1,2]:
		for i in range(1,g.last_room()+1):
			g.jump(stage,i)
			await physics_frame
			if stage == 1 and i == g.last_room():
				assert(g.unlocked() and g.coins >= g.reserve())
				for id in [1,2,3,4]:
					assert(id in g.player.inventory)
				g.hud.shop()
				for id in [5,7,6]:
					g.hud._purchase(id)
				assert(g.player.inventory.size() == 4)
				for id in [4,5,6,7]:
					assert(id in g.player.inventory)
				g.hud._confirm_descend()
				while g.transitioning:
					await process_frame
				break
			for e in g.spawned:
				e.receive_weapon_hit(999, Vector2.RIGHT * 200)
			while g.remaining > 0:
				await physics_frame
			await process_frame
			await process_frame
			if g.hud.ended:
				break
			var money = g.coins
			g.jump(stage,0)
			g.jump(stage,i)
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
			print(stage," ",i," ",g.cleared, g.player.inventory)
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
