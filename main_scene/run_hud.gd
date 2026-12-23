extends CanvasLayer
const DialogueFrame = preload("res://main_scene/dialogue_frame.gd")

@export_range(18, 48) var map_step := 34
@export var panel_color := Color("392326ed")
@export var accent := Color("ffcd71")
@export var cleared_color := Color("89ccab")
@onready var game = get_parent()
@export_range(0.1,1.5,0.05) var menu_fade_seconds := 0.4
@export_range(18,36) var button_font_size := 23
@export_range(40,80) var button_height := 56
var canvas := Control.new()
var backdrop := ColorRect.new()
var box := VBoxContainer.new()
var settings = preload("res://main_scene/settings_panel.tscn").instantiate()
var ended := false
var crops := {}


func _ready() -> void:
	add_child(canvas)
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.draw.connect(_paint)
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color("21161ac9")
	var center := CenterContainer.new()
	backdrop.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	center.add_child(panel)
	panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var padding := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		padding.add_theme_constant_override("margin_" + side, 50)
	panel.add_child(padding)
	padding.add_child(box)
	box.add_theme_constant_override("separation", 12)
	backdrop.hide()
	add_child(settings)
	settings.closed.connect(backdrop.show)


func _style(color: Color, margin: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(16)
	style.set_content_margin_all(margin)
	return style


func _process(_delta: float) -> void:
	if not get_tree().paused:
		canvas.queue_redraw()


func icon(target: CanvasItem, tex: Texture2D, point: Vector2, width: float) -> void:
	if not tex:
		return
	if not crops.has(tex):
		var img := tex.get_image()
		if img.is_compressed():
			img.decompress()
		crops[tex] = Rect2(img.get_used_rect())
	var rect: Rect2 = crops[tex]
	var size := rect.size * width / maxf(1, maxf(rect.size.x, rect.size.y))
	target.draw_texture_rect_region(tex, Rect2(point - size / 2, size), rect)


func _paint() -> void:
	var p = game.player
	if not p or game.room_positions.is_empty():
		return
	_map(canvas.size.x)


func _map(w: float) -> void:
	var bounds := Rect2i(Vector2i.ZERO,Vector2i.ONE)
	for i in game.room_positions.size():
		bounds = bounds.merge(game.footprint(i))
	var origin := Vector2(w-34,36) - Vector2(bounds.end.x - 1,bounds.position.y) * map_step
	var side := Vector2.ONE * map_step * 0.68
	var rects: Array[Rect2] = []
	for i in game.room_positions.size():
		var cell: Rect2i = game.footprint(i)
		var pos := origin + Vector2(cell.position) * map_step
		rects.append(Rect2(pos - side/2,side + Vector2(cell.size - Vector2i.ONE) * map_step))
	for i in rects.size():
		for j in i:
			if game.contact(game.footprint(i),game.footprint(j)) != Vector2i.ZERO:
				var a := origin + Vector2(game.shared_cell(i,j)) * map_step
				var b := origin + Vector2(game.shared_cell(j,i)) * map_step
				canvas.draw_line(a,b,panel_color,6)
	for i in rects.size():
		var rect := rects[i]
		var pt := rect.get_center()
		var tint := cleared_color if i in game.cleared or i == 0 else Color("ba8d77")
		if i == game.shop_room() or i == game.last_room():
			tint = accent if game.unlocked(i) else Color("88525a")
		canvas.draw_rect(rect.grow(3), panel_color)
		canvas.draw_rect(rect,tint)
		if i == game.shop_room():
			canvas.draw_rect(Rect2(pt-side*0.25,side*0.5),panel_color)
		elif i in game.visited and i not in game.cleared and i != game.last_room():
			canvas.draw_circle(pt,4,panel_color)
		if i == game.room:
			canvas.draw_rect(rect.grow(4),Color.WHITE,false,3)
		for drop in game.loot:
			if drop.room == i and drop.id > 0:
				canvas.draw_circle(pt, 6, accent)


func _input(event: InputEvent) -> void:
	if ended or game.transitioning or settings.visible or event.is_echo():
		return
	if event.is_action_pressed("ui_cancel"):
		if backdrop.visible:
			resume()
		else:
			GameAudio.play_sound("暂停游戏")
			_menu("暂停")
			_button("继续游戏",resume)
			_button("设置",_settings)
			_end_buttons()
	elif game.debug_tools and event is InputEventKey and event.pressed and event.keycode == KEY_F1:
		_debug()
	else:
		return
	get_viewport().set_input_as_handled()


func _menu(title: String) -> void:
	get_tree().paused = true
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()
	backdrop.show()
	_label(title,36)


func _label(value: String, size := 21) -> void:
	var label := Label.new()
	label.text = value
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size",size)
	label.add_theme_color_override("font_color",accent)
	box.add_child(label)


func _button(value: String, action: Callable, enabled := true) -> void:
	var btn := Button.new()
	btn.text = value
	btn.disabled = not enabled
	btn.custom_minimum_size = Vector2(390,button_height)
	var frame := DialogueFrame.new()
	frame.corner_size = 20.0
	btn.add_child(frame)
	frame.show_behind_parent = false
	frame.z_index = -1
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	btn.add_theme_font_size_override("font_size",button_font_size)
	for state in ["normal","hover","pressed","disabled","focus"]:
		btn.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	btn.mouse_entered.connect(func(): frame.modulate = Color(1.15, 1.08, 0.88))
	btn.mouse_exited.connect(func(): frame.modulate = Color.WHITE)
	btn.button_down.connect(func(): frame.modulate = Color(0.85, 0.78, 0.72))
	btn.button_up.connect(func(): frame.modulate = Color.WHITE)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.mouse_entered.connect(GameAudio.play_sound.bind("按钮悬停", "", 60))
	if value != "设置" and value != "继续游戏":
		var sound := value if value in ["重新开始", "返回主菜单"] else "按钮确认"
		btn.pressed.connect(GameAudio.play_sound.bind(sound, "按钮确认"))
	btn.pressed.connect(action)
	box.add_child(btn)


func resume() -> void:
	GameAudio.play_sound("继续游戏", "按钮确认")
	backdrop.hide()
	get_tree().paused = false


func _settings() -> void:
	backdrop.hide()
	settings.open()


func finish(won: bool) -> void:
	if ended:
		return
	ended = true
	GameAudio.play_sound("挑战成功" if won else "挑战失败")
	_menu("挑战成功" if won else "挑战失败")
	_label("清房 %d    ·    金币 %d" % [game.cleared.size(),game.coins])
	_end_buttons()


func _end_buttons() -> void:
	_button("重新开始",get_tree().reload_current_scene)
	_button("返回主菜单",_return_menu)


func _return_menu() -> void:
	game.transitioning = true
	backdrop.hide()
	var tree := get_tree()
	var cover := CanvasLayer.new()
	cover.layer = 120
	tree.root.add_child(cover)
	var shade := ColorRect.new()
	cover.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0,0,0,0)
	var fade := tree.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	fade.tween_property(shade,"color:a",1.0,menu_fade_seconds)
	fade.parallel().tween_property(BackgroundMusic,"transition_gain",0.0,menu_fade_seconds)
	fade.tween_callback(tree.change_scene_to_file.bind("res://main_scene/start_menu.tscn"))
	fade.tween_property(shade,"color:a",0.0,menu_fade_seconds)
	fade.parallel().tween_property(BackgroundMusic,"transition_gain",1.0,menu_fade_seconds)
	fade.tween_callback(cover.queue_free)


func _debug() -> void:
	_menu("调试   ·   种子 %d" % game.run_seed)
	_button("无敌   " + ("开" if game.player.invincible else "关"),func(): game.player.invincible = not game.player.invincible; _debug())
	_button("全部武器",func():
		for id in game.catalog.size():
			game.player.obtain(id)
		resume())
	_button("金币 +%d" % game.debug_coins,func(): game.coins += game.debug_coins; resume())
	_button("清空敌人",func():
		for enemy in game.spawned:
			enemy.queue_free()
		resume())
	for scene in [game.Slime,game.Mint,game.Machine,game.Burger]:
		_button("生成   " + scene.resource_path.get_file().get_basename(),_spawn.bind(scene))
	var select := OptionButton.new()
	for i in game.room_positions.size():
		var title := "房间 %d" % i
		if i == 0:
			title = "起点"
		elif i == game.shop_room():
			title = "补给站"
		elif i == game.last_room():
			title = "最后一战"
		select.add_item(title)
	box.add_child(select)
	_button("跳转",func():
		var target := select.selected
		resume()
		game.jump(target))
	_button("继续",resume)


func _spawn(scene: PackedScene) -> void:
	game.spawn_enemy(scene,Vector2.ZERO)
	resume()
