extends CanvasLayer

const FULL = preload("res://asset/frame/heart_01.png")
const EMPTY = preload("res://asset/frame/heart_02.png")
@export_range(20, 75) var heart_size := 50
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
	panel.add_theme_stylebox_override("panel", _style(panel_color, 32))
	panel.add_child(box)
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
	var w := canvas.size.x
	for i in p.max_health:
		icon(canvas, FULL if i < p.health else EMPTY, Vector2(56 + i * heart_size, 50), heart_size)
	_map(w)


func _map(w: float) -> void:
	var bounds := Rect2i(Vector2i.ZERO,Vector2i.ONE)
	for cell in game.room_positions:
		bounds = bounds.merge(Rect2i(cell, Vector2i.ONE))
	var origin := Vector2(w-34,36) - Vector2(bounds.end.x - 1,bounds.position.y) * map_step
	var side := Vector2.ONE * map_step * 0.68
	for cell in game.room_positions:
		var pt: Vector2 = origin + Vector2(cell) * map_step
		for d in [Vector2i.RIGHT,Vector2i.DOWN]:
			if cell + d in game.room_positions:
				canvas.draw_line(pt,pt + Vector2(d) * map_step,panel_color,6)
	for i in game.room_positions.size():
		var pt: Vector2 = origin + Vector2(game.room_positions[i]) * map_step
		var rect := Rect2(pt-side/2,side)
		var tint := cleared_color if i in game.cleared or i == 0 else Color("ba8d77")
		if i == game.last_room():
			tint = accent if game.unlocked() else Color("88525a")
		canvas.draw_rect(rect.grow(3), panel_color)
		canvas.draw_rect(rect,tint)
		if i in game.visited and i not in game.cleared and i != game.last_room():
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


func _button(value: String, action: Callable, enabled := true, texture: Texture2D = null) -> void:
	var btn := Button.new()
	btn.text = value
	btn.disabled = not enabled
	btn.custom_minimum_size = Vector2(390,button_height)
	if texture:
		btn.icon = texture
		btn.expand_icon = true
		btn.add_theme_constant_override("icon_max_width",button_height - 12)
	btn.add_theme_font_size_override("font_size",button_font_size)
	for state in ["normal","hover","pressed","disabled","focus"]:
		var color: Color = {"normal":"885040","hover":"ad6040","pressed":"713933","disabled":"503839","focus":"00000000"}[state]
		btn.add_theme_stylebox_override(state,_style(color,10))
	btn.pressed.connect(GameAudio.play_sound.bind("confirm"))
	btn.pressed.connect(action)
	box.add_child(btn)


func resume() -> void:
	backdrop.hide()
	get_tree().paused = false


func _settings() -> void:
	backdrop.hide()
	settings.open()


func finish(won: bool) -> void:
	if ended:
		return
	ended = true
	_menu("挑战成功" if won else "挑战失败")
	_label("第 %d 层    ·    本层清房 %d    ·    金币 %d" % [game.stage,game.cleared.size(),game.coins])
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


func shop() -> void:
	_menu("补给站   ·   %d 金币" % game.coins)
	_label("购买后自动装备   ·   回血只使用装备预算以外的金币")
	for id in [7,5,6,-2]:
		var title: String = "恢复 %d 点生命" % game.heal_amount if id == -2 else game.catalog[id].title
		var cost := "已获得" if id in game.player.inventory else "%d 金币" % game.price(id)
		_button(title + "      " + cost,_purchase.bind(id),game.can_buy(id),FULL if id == -2 else game.catalog[id].icon)
		if id > 0:
			_label(game.catalog[id].description)
	_button("继续探索",resume)
	_button("前往第二层",_confirm_descend)


func _confirm_descend() -> void:
	for id in [5,6,7]:
		if id not in game.player.inventory:
			_menu("还有装备未购买")
			_label("前往第二层后无法返回商店")
			_button("继续购买",shop)
			_button("直接出发",_descend)
			return
	_descend()


func _purchase(id: int) -> void:
	game.buy(id)
	shop()


func _descend() -> void:
	resume()
	game._travel(Vector2i.ZERO,true)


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
	for stage in [1,2]:
		var count: int = game.first_floor.size() if stage == 1 else game.second_floor.size()
		for i in count + 2:
			select.add_item("第 %d 层   房间 %d" % [stage,i])
			select.set_item_metadata(select.item_count-1,Vector2i(stage,i))
	box.add_child(select)
	_button("跳转",func():
		var target: Vector2i = select.get_item_metadata(select.selected)
		resume()
		game.jump(target.x,target.y))
	_button("继续",resume)


func _spawn(scene: PackedScene) -> void:
	game.spawn_enemy(scene,Vector2.ZERO)
	resume()
