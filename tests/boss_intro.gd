# godot --headless --fixed-fps 60 --script res://tests/boss_intro.gd
extends SceneTree

var passed := false


func _watchdog() -> void:
	await create_timer(25.0, true).timeout
	if not passed:
		push_error("Boss intro timed out")
		quit(1)


func _initialize() -> void:
	_watchdog.call_deferred()
	run.call_deferred()


func _press_key(code: Key) -> void:
	var down := InputEventKey.new()
	down.keycode = code
	down.physical_keycode = code
	down.pressed = true
	Input.parse_input_event(down)
	var up := InputEventKey.new()
	up.keycode = code
	up.physical_keycode = code
	up.pressed = false
	Input.parse_input_event(up)


func _click_mouse() -> void:
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	Input.parse_input_event(down)
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	Input.parse_input_event(up)


func run() -> void:
	var g = load("res://main_scene/rooms.tscn").instantiate()
	root.add_child(g)
	current_scene = g
	await physics_frame
	var intro = g.get_node("BossIntro")
	assert(intro is CanvasLayer)
	assert(intro.layer == 90)
	assert(intro.process_mode == Node.PROCESS_MODE_ALWAYS)
	assert(not intro.playing and not intro.visible)
	assert(not g.boss_intro_played)
	assert(intro.boss_name != "" and intro.splash_text != "")
	assert(intro.continue_prompt != "")

	# 缩短时长，便于在无头测试里跑完整个生命周期。
	intro.hold_seconds = 0.25
	intro.exit_seconds = 0.10

	# 模拟 _travel 进入 Boss 房时游戏处于暂停、过场锁定的状态。
	g.room = g.last_room()
	g.transitioning = true
	paused = true
	g._enter_with_intro(Vector2i.ZERO)
	assert(g.boss_intro_played)
	for i in 3:
		await process_frame
	assert(intro.playing and intro.visible and not intro._exiting and not intro._waiting)

	# 播放过程中不能跳过：直接调用 skip() 或按键都无效。
	intro.skip()
	assert(intro.playing and not intro._exiting and not intro._waiting)
	_press_key(KEY_SPACE)
	await process_frame
	assert(intro.playing and not intro._exiting and not intro._waiting)

	# 播完后进入等待按键状态，不会自动退场。
	var guard := 0
	while not intro._waiting and guard < 120:
		await process_frame
		guard += 1
	assert(intro._waiting and intro.playing and not intro._exiting)
	for i in 40:
		await process_frame
	assert(intro._waiting and intro.playing and not intro._exiting and intro.visible)

	# 播完后按键才会淡出并继续流程。
	_press_key(KEY_SPACE)
	await process_frame
	assert(intro._exiting and not intro._waiting)
	for i in 20:
		await process_frame
	assert(not intro.playing and not intro.visible)
	paused = false
	g.transitioning = false

	# 同一局不再重复触发。
	g.boss_intro_played = true
	g._enter_with_intro(Vector2i.ZERO)
	await process_frame
	assert(not intro.playing and not intro.visible)

	# 再次播放：同样必须等完整播完并按键（鼠标）才退场。
	intro.play()
	guard = 0
	while not intro._waiting and guard < 120:
		await process_frame
		guard += 1
	assert(intro._waiting and intro.playing and not intro._exiting)
	for i in 30:
		await process_frame
	assert(intro._waiting and intro.playing and not intro._exiting and intro.visible)
	_click_mouse()
	await process_frame
	assert(intro._exiting and not intro._waiting)
	for i in 20:
		await process_frame
	assert(not intro.playing and not intro.visible)

	root.get_node("BackgroundMusic").stop()
	for channel in root.get_node("GameAudio").channels:
		channel.stop()
	OS.delay_msec(250)
	passed = true
	print("Boss intro passed")
	quit()
