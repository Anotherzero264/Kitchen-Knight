# godot --headless --fixed-fps 60 --script res://tests/shop_tip.gd
extends SceneTree

var passed := false

func _watchdog():
	await create_timer(25.0, true).timeout
	if not passed:
		push_error("Shop tip timed out")
		quit(1)

func _initialize():
	_watchdog.call_deferred()
	run.call_deferred()

func run():
	var g = load("res://main_scene/rooms.tscn").instantiate()
	root.add_child(g)
	current_scene = g
	await physics_frame
	var music = root.get_node("BackgroundMusic")
	assert(music.shop_music != null)
	assert(music.stream == music.gameplay_music)
	var tip = g.get_node("TipMouse")
	# The mouse must share the player's layer and be a child of the y-sorted room root.
	assert(g.y_sort_enabled and tip.get_parent() == g)
	assert(tip.z_index == g.get_node("Player").z_index)
	assert(tip.get_node("EditableDialogue").z_index == 20)
	assert(not tip.get_node("EditableDialogue").z_as_relative)
	assert(g.utensil_doors.size() > 0)
	var player_z = g.get_node("Player").z_index
	for direction in g.utensil_doors:
		var door = g.utensil_doors[direction]
		assert(door.get_parent() == g)
		assert(door.z_index == player_z)
		assert(door.position == g.door_centers[direction])
	g.jump(g.shop_room())
	await process_frame
	assert(music.stream == music.shop_music and music.playing)
	var shop = g.get_node("Shop")
	assert(shop.reply == shop.greeting)
	assert(shop.get_node("EditableDialogue/Text").text == shop.greeting)
	shop.reply_left = 0.0
	await process_frame
	assert(shop.get_node("EditableDialogue/Text").text == shop.browse)
	g.jump(0)
	await process_frame
	assert(music.stream == music.gameplay_music and music.playing)
	assert(tip.tip_text == "用鼠标滚轮切换武器！")
	# Doors stay under the y-sorted room root across room shell swaps.
	assert(g.utensil_doors.size() > 0)
	for direction in g.utensil_doors:
		var door = g.utensil_doors[direction]
		assert(door.get_parent() == g)
		assert(door.position == g.door_centers[direction])
	assert(not tip.visible and not tip.get_node("EditableDialogue").visible)
	g.jump(1)
	await physics_frame
	for enemy in g.spawned:
		enemy.receive_weapon_hit(999, Vector2.RIGHT * 200)
	while g.remaining > 0:
		await physics_frame
	await process_frame
	await process_frame
	assert(g.bags.size() == 1 and g.bags[0].weapon > 0)
	g.player.position = g.bags[0].node.position
	g._collect(0.01)
	assert(g.bags[0].opened)
	for i in 100:
		await physics_frame
	assert(g.tip_mouse_used and g.tip_mouse_room == 1 and g.tip_mouse_landed)
	assert(tip.visible and tip.get_node("EditableDialogue").visible)
	assert(tip.get_node("EditableDialogue/Text").text == tip.tip_text)
	g.jump(0)
	await process_frame
	assert(not tip.visible)
	g.jump(1)
	await process_frame
	assert(tip.visible and not tip.get_node("EditableDialogue").visible)
	# A later weapon bag must not spawn the mouse again.
	g.jump(2)
	await physics_frame
	for enemy in g.spawned:
		enemy.receive_weapon_hit(999, Vector2.RIGHT * 200)
	while g.remaining > 0:
		await physics_frame
	await process_frame
	await process_frame
	g.player.position = g.bags.back().node.position
	g._collect(0.01)
	assert(g.bags.back().opened and g.tip_mouse_room == 1)
	root.get_node("BackgroundMusic").stop()
	for channel in root.get_node("GameAudio").channels:
		channel.stop()
	OS.delay_msec(350)
	passed = true
	print("Shop tip passed")
	quit()
