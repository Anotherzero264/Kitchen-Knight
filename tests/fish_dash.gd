# godot --headless --fixed-fps 60 --script res://tests/fish_dash.gd
extends SceneTree


func _initialize() -> void:
	run.call_deferred()
	create_timer(24.0).timeout.connect(func(): quit(1))


func run() -> void:
	# Headless windows can default to square, which exposes the entire room vertically.
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	root.size = Vector2i(1920,1080)
	var game = load("res://main_scene/boss_test.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	assert(game.room == game.last_room() and game.remaining == 1)
	assert(game.player.position == game.player_start)
	assert(game.player.inventory.size() == 8)
	for id in game.catalog.size():
		assert(game.player.equipped == id)
		game.player.cycle(1)
	assert(game.player.equipped == 0)
	var Fish = load("res://enemy/fish_boss.gd")
	var fish = game.spawned[0]
	assert(fish.sprite is AnimatedSprite2D and fish.sprite.animation == &"idle")
	# Exercise both the authored dash and a longer wall-limited route.
	if "--long-dash" in OS.get_cmdline_user_args():
		fish.dash_speed = 2000.0
		fish.dash_distance = 1000.0
	assert(fish.get_node("FootPivot/Fish").global_scale.is_equal_approx(Vector2.ONE))
	assert(fish.pose_index == 0 and is_zero_approx(fish.sprite.rotation))
	var original_cut: float = fish.upright_head_cut
	var upright: AtlasTexture = fish.sprite.sprite_frames.get_frame_texture(&"idle", 0)
	var top_y := upright.atlas.get_image().get_region(Rect2i(upright.region)).get_used_rect().position.y - upright.get_height() * 0.5
	for cut in [0.0, 120.0, 500.0]:
		fish.upright_head_cut = cut
		fish._align_feet()
		var shape: PackedVector2Array = fish.get_node("CollisionPolygon2D").polygon
		assert(shape.size() >= 3 and shape == fish.get_node("ContactAttackArea/CollisionPolygon2D").polygon)
		var first_y := INF
		for p in shape:
			first_y = minf(first_y, p.y)
		assert(first_y < top_y + 60.0 if cut == 0.0 else absf(first_y - top_y - cut) < 1.0)
	fish.upright_head_cut = original_cut
	fish._align_feet()
	# The editor preview must put all five visible bottom edges on the same line.
	for i in 5:
		var atlas: AtlasTexture = fish.sprite.sprite_frames.get_frame_texture(&"prepare", i)
		var pixels := atlas.atlas.get_image().get_region(Rect2i(atlas.region))
		var bottom := pixels.get_used_rect().end.y + atlas.margin.position.y - atlas.get_height() * 0.5
		assert(is_zero_approx(bottom + fish.walk_wobble.rest_position.y))
		var outline: PackedVector2Array = fish._visible_outline(atlas)
		var inset: PackedVector2Array = fish._visible_outline(atlas, true)
		assert(inset.size() > 3)
		for vertex in inset:
			assert(Geometry2D.is_point_in_polygon(vertex, outline))
		print("Pose ", i, " vertices ", inset.size())
		var max_y := -INF
		for point in outline:
			max_y = maxf(max_y,point.y)
		assert(absf(max_y - bottom) <= 1.0)
	game.player.position = Vector2(850,0)
	fish.time_left = 0.5
	var start: Vector2 = fish.position
	await create_timer(0.35).timeout
	assert(fish.position.x > start.x)
	var hits := 0
	var original_hp: int = game.player.health
	for i in 3:
		var poses := []
		var clips := []
		var peak := 0.0
		var hop_start: Vector2 = fish.position
		var drift_start: Vector2 = fish.position
		var skid := 0.0
		var overshoot := 0.0
		var turn_sign := 0.0
		var drift_frames := 0
		var drift_peak := 0.0
		var drift_bends := Vector2.ZERO
		var previous_velocity: Vector2 = fish.drive_velocity
		var previous_heading: Vector2 = fish.heading
		var previous_position: Vector2 = fish.position
		var previous_yaw := 0.0
		var airborne := 0
		while fish.phase != Fish.Phase.DASH:
			if i > 0:
				assert(fish.phase == Fish.Phase.DRIFT)
				drift_peak = maxf(drift_peak, fish.flop_lift)
				drift_bends.x = minf(drift_bends.x, fish.bend_angle)
				drift_bends.y = maxf(drift_bends.y, fish.bend_angle)
				var dt := 1.0 / Engine.physics_ticks_per_second
				var arc: float = fish.position.distance_to(previous_position) / fish.turning_radius
				assert(absf(previous_heading.angle_to(fish.heading)) <= arc + 0.0001)
				previous_position = fish.position
				assert(absf(previous_heading.angle_to(fish.heading)) <= deg_to_rad(fish.drift_turn_speed) * dt + 0.0001)
				assert(absf(fish.yaw_speed - previous_yaw) <= deg_to_rad(fish.drift_turn_acceleration) * dt + 0.0001)
				previous_heading = fish.heading
				previous_yaw = fish.yaw_speed
				drift_frames += 1
				if fish.drive_velocity.length() > 10:
					skid = maxf(skid, absf(fish.heading.angle_to(fish.drive_velocity)))
				if i == 1 and drift_frames == 2:
					assert(fish.drive_velocity.distance_to(previous_velocity) < 100)
				previous_velocity = fish.drive_velocity
				var target = fish.position.direction_to(game.player.position)
				if drift_frames == 1:
					turn_sign = signf(fish.heading.angle_to(target))
				overshoot = maxf(overshoot, turn_sign * target.angle_to(fish.heading))
			if fish.sprite.animation == &"prepare":
				peak = maxf(peak, fish.lift)
				if fish.lift > 0:
					airborne += 1
			else:
				assert(is_zero_approx(fish.lift))
				hop_start = fish.position
			if fish.sprite.animation not in clips:
				clips.append(fish.sprite.animation)
			if poses.is_empty() or poses.back() != fish.pose_index:
				poses.append(fish.pose_index)
			await physics_frame
		if i == 0:
			assert(poses == [0,1,2,3,4] and &"prepare" in clips)
			assert(airborne > 0.5 * Engine.physics_ticks_per_second)
			assert(peak > fish.hop_height * 0.95 and is_zero_approx(fish.lift))
			assert(absf(fish.position.distance_to(hop_start) - fish.dash_travelled - fish.hop_distance) < 1.0)
		else:
			print("Drift ", i, " seconds ", float(drift_frames) / Engine.physics_ticks_per_second,
				" skid ", rad_to_deg(skid), " overshoot ", rad_to_deg(overshoot))
			assert(poses == [4] and clips == [&"dash"] and airborne == 0)
			assert(drift_peak > fish.flop_height * 0.9)
			assert(drift_bends.x < -0.9 and drift_bends.y > 0.6)
			assert(fish.position.distance_to(drift_start) > 100)
			assert(skid > deg_to_rad(3.0) and overshoot > deg_to_rad(1.0))
			assert(rad_to_deg(overshoot) < 45.0)
		assert(fish.dashes_left == 3-i)
		var heading: Vector2 = fish.heading
		assert(heading.dot(fish.position.direction_to(game.player.position)) > 0.99)
		fish.receive_weapon_hit(1, Vector2.UP * 900)
		if i == 0:
			while game.player.health == original_hp:
				await physics_frame
			game.player.invincible = true
			game.player.knockback_velocity = Vector2.ZERO
		if i == 1:
			game.player.position = Vector2(1200,0)
		if i == 2:
			fish.weapon_status.slow_fraction = 0.5
			fish.weapon_status.slow_remaining = 3.0
		var ticks := 0
		var dash_peak := 0.0
		var dash_bends := Vector2.ZERO
		while fish.phase == Fish.Phase.DASH:
			ticks += 1
			dash_peak = maxf(dash_peak, fish.flop_lift)
			var bend: float = fish.sprite.material.get_shader_parameter(&"bend")
			dash_bends.x = minf(dash_bends.x, bend)
			dash_bends.y = maxf(dash_bends.y, bend)
			assert(fish.sprite.animation == &"dash")
			assert(fish.pose_index == 4)
			assert(heading.is_equal_approx(fish.heading))
			await physics_frame
		print("Segment ", i+1, " distance ", fish.dash_travelled)
		assert(dash_peak > fish.flop_height * 0.9 if i > 0 else is_zero_approx(dash_peak))
		if i > 0:
			assert(dash_bends.x < -0.9 and dash_bends.y > 0.6)
		else:
			assert(dash_bends == Vector2.ZERO)
		assert(fish.dash_travelled <= fish.dash_distance + fish.dash_speed / Engine.physics_ticks_per_second + 1)
		if i == 0:
			assert(fish.drive_velocity.length() > fish.dash_speed * 0.5)
			assert(fish.dash_travelled >= fish.dash_distance or fish.test_move(fish.global_transform, heading * (fish.dash_speed * fish.dash_speed / (2.0 * fish.brake_force) + fish.wall_brake_margin)))
			assert(not fish.test_move(fish.global_transform, heading * fish.wall_brake_margin))
			game.player.position = Vector2(fish.position.x,-820)
		if i == 1:
			assert(fish.dash_travelled >= fish.dash_distance or fish._wall_ahead(1.0 / 60.0))
			assert(not fish.test_move(fish.global_transform, heading * fish.wall_brake_margin))
			game.player.position = Vector2.ZERO
		if i == 2:
			assert(fish.phase == Fish.Phase.DRIFT and fish.heading.is_equal_approx(heading))
			if fish.dash_travelled >= fish.dash_distance:
				assert(fish.drive_velocity.length() > fish.rise_speed)
			assert(ticks > fish.dash_travelled / fish.dash_speed * Engine.physics_ticks_per_second)
		hits += 1
		print("Dash ", hits, " reached ", fish.position)
		if i < 2:
			assert(fish.phase == Fish.Phase.DRIFT)
	assert(fish.dashes_left == 0)
	var endpoint: Vector2 = fish.position
	var final_heading: Vector2 = fish.heading
	var slide: Vector2 = fish.drive_velocity.normalized()
	var coasting: bool = fish.drive_velocity.length() > fish.rise_speed
	game.player.position = endpoint - final_heading * 600
	while fish.phase == Fish.Phase.DRIFT:
		assert(fish.sprite.animation == &"dash" and fish.flip_time < 0.0)
		assert(fish.heading.is_equal_approx(final_heading))
		var speed_before: float = fish.drive_velocity.length()
		await physics_frame
		assert(fish.drive_velocity.length() < speed_before or is_zero_approx(speed_before))
		if speed_before <= fish.rise_speed:
			assert(fish.phase == Fish.Phase.CHASE)
	if coasting:
		assert((fish.position - endpoint).dot(slide) > 1.0)
	assert(fish.sprite.animation == &"recover" and fish.drive_velocity.length() <= fish.rise_speed)
	var rise_start: Vector2 = fish.position
	while fish.rise_left > 0.0:
		assert(fish.heading.is_equal_approx(final_heading))
		await physics_frame
	if coasting:
		assert((fish.position - rise_start).dot(slide) > 1.0)
	assert(fish.phase == Fish.Phase.CHASE)
	assert(fish.sprite.animation == &"idle")
	assert(is_zero_approx(fish.sprite.material.get_shader_parameter(&"bend")))
	assert(fish.pose_index == 0 and is_zero_approx(fish.sprite.rotation))
	# Compare free braking at two entry speeds, with no wall or player in the path.
	var previous_runout := 0.0
	var previous_ticks := 0
	for speed in [1000.0, 2000.0]:
		fish.phase = Fish.Phase.DRIFT
		fish.heading = Vector2.RIGHT
		fish.drive_velocity = Vector2.RIGHT * speed
		var distance := 0.0
		var steps := 0
		while fish.drive_velocity.length() > fish.move_speed and steps < 300:
			var before: float = fish.drive_velocity.length()
			fish._integrate_drive(1.0 / 60.0)
			var after: float = fish.drive_velocity.length()
			assert(after < before and before - after <= fish.brake_force / 60.0 + 0.01)
			distance += after / 60.0
			steps += 1
		assert(steps < 300 and steps > previous_ticks and distance > previous_runout)
		print("Brake ",speed," to ",fish.move_speed,": ",distance," px, ",steps," steps")
		previous_ticks = steps
		previous_runout = distance
	# Relaunch retains lateral momentum and waits for contact before adding speed.
	fish.drive_velocity = Vector2(0, 240)
	fish._start_dash(Vector2.RIGHT)
	assert(fish.drive_velocity == Vector2(0, 240))
	fish._integrate_drive(1.0 / 60.0)
	assert(fish.drive_velocity.x == 0.0 and fish.drive_velocity.y < 240.0)
	fish.flop_elapsed = fish.flop_duration * fish.slap_times.x
	fish._integrate_drive(1.0 / 60.0)
	var launched: Vector2 = fish.drive_velocity
	assert(launched.x > 0.0 and launched.y > 0.0)
	fish._integrate_drive(1.0 / 60.0)
	assert(fish.drive_velocity.length() < launched.length())
	assert(fish.drive_velocity.normalized().is_equal_approx(launched.normalized()))
	# Restart a turn from rest: no motion or yaw before the first slap.
	fish.phase = Fish.Phase.DRIFT
	fish.flop_duration = fish.drift_flop_seconds
	fish.flop_elapsed = 0.0
	fish.next_slap = 0
	fish.position = Vector2.ZERO
	game.player.position = Vector2(0,-900)
	fish.wall_normal = Vector2.ZERO
	fish.weapon_status.slow_remaining = 0
	fish.weapon_status.slow_fraction = 0
	fish.dashes_left = 1
	fish.drive_velocity = Vector2.ZERO
	fish.heading = Vector2.RIGHT
	fish.yaw_speed = 0.0
	fish._steer(1.0/60,Vector2.ZERO)
	fish._integrate_drive(1.0/60)
	assert(fish.drive_velocity == Vector2.ZERO)
	assert(fish.heading == Vector2.RIGHT)
	for frame in 18:
		await physics_frame
	assert(fish.position.x > 30 and fish.heading.y < -0.05)
	# A circling player cannot keep moving the aim past the lock deadline.
	fish.turn_elapsed = fish.aim_lock_seconds
	fish.flip_time = -1.0
	fish.locked_aim = Vector2.ZERO
	fish.wall_normal = Vector2.ZERO
	fish.drive_velocity = Vector2.RIGHT * 200
	fish.heading = Vector2.RIGHT
	fish.yaw_speed = 1.5
	game.player.position = fish.position + Vector2.DOWN * 900
	fish._steer(1.0/60, Vector2.ZERO)
	assert(fish.phase == Fish.Phase.DRIFT and fish.locked_aim.is_equal_approx(Vector2.DOWN))
	game.player.position = fish.position + Vector2.LEFT * 900
	fish.heading = Vector2.DOWN.rotated(deg_to_rad(-18.0))
	fish._steer(1.0/60, Vector2.ZERO)
	assert(fish.phase == Fish.Phase.DASH)
	fish.heading = Vector2.RIGHT
	fish.flop_duration = 0.0
	fish._update_facing()
	fish.phase = Fish.Phase.DRIFT
	fish.heading = Vector2.LEFT
	fish._update_facing()
	assert(not fish.sprite.flip_h and fish.flip_time == 0.0)
	var takeoff: float = fish.flip_seconds * (1.0 - fish.flip_air_ratio) * 0.625
	var airborne_time: float = fish.flip_seconds * fish.flip_air_ratio
	var landing := takeoff + airborne_time
	fish.flip_time = takeoff * 0.6
	fish._update_facing()
	assert(fish.bend_angle < -1.0 and not fish.sprite.flip_h)
	fish.flip_time = takeoff + airborne_time * 0.5
	fish._update_facing()
	assert(not fish.sprite.flip_h and fish.flop_lift > fish.flip_height * 0.95)
	assert(absf(fish.spin + PI / 2) < 0.01)
	fish.flip_time = landing - airborne_time * 0.02
	fish._update_facing()
	assert(absf(fish.spin + PI) < 0.01)
	assert(fish.roll < -0.99)
	fish.flip_time = landing - 0.00001
	fish._update_facing()
	var before_landing: Vector2 = fish.sprite.to_global(fish.bend_center)
	var before_shadow: Vector2 = fish.walk_wobble.shadow.position
	fish.flip_time = landing + 0.00001
	fish._update_facing()
	assert(before_landing.distance_to(fish.sprite.to_global(fish.bend_center)) < 1.0)
	assert(before_shadow.distance_to(fish.walk_wobble.shadow.position) < 1.0)
	fish.flip_time = landing + 0.01
	fish._update_facing()
	assert(fish.sprite.flip_h and is_zero_approx(fish.spin))
	fish.phase = Fish.Phase.DASH
	fish.heading = Vector2.RIGHT
	fish._update_facing()
	assert(not fish.sprite.flip_h and fish.flip_time < 0 and fish.flop_lift == 0.0)
	for degrees in range(-180, 181):
		fish.heading = Vector2.from_angle(deg_to_rad(degrees))
		fish._update_facing()
		assert(fish.sprite.flip_h == (fish.heading.x < 0))
		var pitch: float = fish.sprite.rotation * (-1 if fish.sprite.flip_h else 1)
		assert(absf(pitch) <= deg_to_rad(fish.max_dash_tilt) + 0.00001)
		assert(is_equal_approx(pitch, fish.heading.y * deg_to_rad(fish.max_dash_tilt)))
		var shadow: Sprite2D = fish.walk_wobble.shadow
		var collision: CollisionPolygon2D = fish.get_node("CollisionPolygon2D")
		assert(collision.polygon.size() > 3)
		assert(collision.polygon == fish.get_node("ContactAttackArea/CollisionPolygon2D").polygon)
		assert(is_zero_approx(shadow.rotation) and shadow.offset == Vector2.ZERO)
		assert(is_equal_approx(shadow.position.y, fish.dash_shadow_offset.y))
		var left := INF
		var right := -INF
		for point: Vector2 in fish.outlines[fish.sprite.sprite_frames.get_frame_texture(&"dash", 0)]:
			if fish.sprite.flip_h:
				point.x *= -1
			var pixel: Vector2 = fish.to_local(fish.sprite.to_global(point))
			left = minf(left, pixel.x)
			right = maxf(right, pixel.x)
		assert(absf((left + right) * 0.5 + fish.dash_shadow_offset.x - shadow.position.x) < 0.01)
	reload_current_scene()
	await scene_changed
	assert(current_scene.room == current_scene.last_room())
	assert(current_scene.player.inventory.size() == 8 and current_scene.remaining == 1)
	current_scene.process_mode = Node.PROCESS_MODE_DISABLED
	root.get_node("BackgroundMusic").stop()
	for channel in root.get_node("GameAudio").channels:
		channel.stop()
		channel.stream = null
	await process_frame
	OS.delay_msec(350)
	print("Fish dash passed")
	quit()
