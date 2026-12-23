@tool
extends Node2D
const DialogueFrame = preload("res://main_scene/dialogue_frame.gd")
const CHEESE = preload("res://asset/frame/cheese.png")
@export_range(16, 120, 1) var price_icon_size := 42.0

const FRAME := [
	preload("res://asset/frame/frame_left_top.png"), preload("res://asset/frame/frame_top.png"), preload("res://asset/frame/frame_right_top.png"),
	preload("res://asset/frame/frame_left.png"), preload("res://asset/frame/frame_fill.png"), preload("res://asset/frame/frame_right.png"),
	preload("res://asset/frame/frame_left_bottom.png"), preload("res://asset/frame/frame_bottom.png"), preload("res://asset/frame/frame_right_bottom.png")
]
const TAIL = preload("res://asset/frame/frame_bubbletail.png")
const HEART = preload("res://asset/frame/heart_01.png")
const PREVIEW := {
	7: preload("res://asset/weapon/knife_heated.png"),
	5: preload("res://asset/weapon/toaster/toaster_0003.png"),
	1: preload("res://asset/weapon/sauce_01_default.png"),
	2: preload("res://asset/weapon/sauce_02_default.png"),
	3: preload("res://asset/weapon/sauce_03_default.png")
}
const PREVIEW_PRICES := {7:10, 5:12, 6:8, -2:3}
@export_group("Goods")
@export var gatling_bottle_spacing := 42.0
@export_range(40,320) var interaction_radius := 175
@export_range(20, 180, 1) var purchase_radius := 95.0
@export_range(50,180) var price_offset := 112
@export_range(20,48) var price_size := 34
@export var price_color := Color("fff0ac")
@export_group("Dialogue")
@export var greeting := "欢迎光临！我这里有些...好..好东西"
@export var returning := "还有芝..芝士吗?"
@export var thanks := "芝..芝士好吃 ! YES ! YES !"
@export var healed := "红色难吃 ! 芝士好吃 !"
@export var toaster_thanks := "试试用你右边的老鼠"
## 没有对话时气泡里常驻显示的提示。
@export var browse := "慢慢挑！"
@export var full_health := "生命已经满啦！"
## 芝士不够时的提示，%d 会替换成还差的芝士数量。
@export var not_enough_cheese := "还差 %d 块芝士。"
@export var keep_money_for_gear := "先留够买装备的钱吧！"
@export var need_all_sauces := "先集齐三种酱料吧！"
@export var speech_offset := Vector2(0,-190)
@export_range(0.5,10,0.1) var reply_seconds := 2.8
@export_range(20,42) var font_size := 30
@export var info_offset := Vector2(0, 320)
@export_range(400, 1000) var max_text_width := 760
@export var ink := Color("50245a")
@export_range(0.4,1.2,0.05) var frame_scale := 0.72

@onready var stands := {7:$HeatedKnife, 5:$Toaster, 6:$Gatling, -2:$Heart}
@onready var dialogue: Node2D = $Dialogue
@onready var keeper: Sprite2D = $Shopkeeper
var game
var selected := 0
var reply := ""
var reply_left := 0.0
var crops := {}
var last_display := []
var touched_goods := {}


func _ready() -> void:
	if not Engine.is_editor_hint() and get_parent().has_method("shop_room"):
		game = get_parent()
	dialogue.draw.connect(_draw_dialogue)


func welcome(first_visit: bool) -> void:
	selected = 0
	touched_goods.clear()
	last_display.clear()
	_say(greeting if first_visit else returning)


func _say(line: String) -> void:
	GameAudio.play_sound("店主说话")
	reply = line
	reply_left = reply_seconds


func nearest() -> int:
	var best := float(interaction_radius)
	var result := 0
	for id in stands:
		if id in game.player.inventory:
			continue
		var distance: float = stands[id].global_position.distance_to(game.player.global_position)
		if distance <= best:
			result = id
			best = distance
	return result


func _process(delta: float) -> void:
	if not is_visible_in_tree() or not is_node_ready():
		return
	if game:
		var previous := selected
		selected = nearest() if game.remaining == 0 else 0
		if selected != 0 and selected != previous:
			GameAudio.play_sound("靠近商品", "", 100)
		reply_left = maxf(0, reply_left - delta)
		keeper.flip_h = game.player.global_position.x > keeper.global_position.x
		var display := [selected,reply if reply_left > 0 else "",game.coins,game.player.health,game.player.inventory.duplicate()]
		if display == last_display:
			return
		last_display = display
	elif not Engine.is_editor_hint():
		return
	queue_redraw()
	dialogue.queue_redraw()


func _reason(id: int) -> String:
	if id == -2 and game.player.health >= game.player.max_health:
		return full_health
	if game.coins < game.price(id):
		return not_enough_cheese % (game.price(id) - game.coins)
	if id == -2 and not game.can_buy(id):
		return keep_money_for_gear
	if id == 6 and not game.can_buy(id):
		return need_all_sauces
	return ""


func purchase_nearest() -> void:
	if not visible or game.room != game.shop_room() or game.remaining > 0:
		return
	var id := nearest()
	if id == 0:
		_say(greeting)
		return
	if not game.can_buy(id):
		GameAudio.play_sound("购买失败")
		_say(_reason(id))
		return
	game.buy(id)
	selected = nearest()
	_say(healed if id == -2 else thanks)


func collect_touched_goods() -> void:
	if not visible or game.room != game.shop_room() or game.remaining > 0:
		return
	for id in stands:
		var touching: bool = stands[id].global_position.distance_to(game.player.global_position) <= purchase_radius
		if not touching:
			touched_goods.erase(id)
			continue
		if touched_goods.has(id) or id in game.player.inventory:
			continue
		touched_goods[id] = true
		if not game.can_buy(id):
			GameAudio.play_sound("购买失败")
			_say(_reason(id))
			continue
		game.buy(id)
		selected = nearest()
		_say(healed if id == -2 else toaster_thanks if id == 5 else thanks)


func _icon(id: int, center: Vector2) -> void:
	var tex: Texture2D = HEART
	if id != -2:
		tex = game.catalog[id].icon if game else PREVIEW[id]
	if not tex:
		return
	if not crops.has(tex):
		var img := tex.get_image()
		if img.is_compressed():
			img.decompress()
		crops[tex] = Rect2(img.get_used_rect())
	var region: Rect2 = crops[tex]
	var extent := region.size
	draw_texture_rect_region(tex, Rect2(center - extent * 0.5,extent),region)


func _draw() -> void:
	if not is_node_ready():
		return
	for id in stands:
		if game and id in game.player.inventory:
			continue
		var center: Vector2 = stands[id].position
		if id == 6:
			for bottle in [1,3,2]:
				var offset := Vector2((bottle-2)*gatling_bottle_spacing, 12.0 if bottle == 2 else -12.0)
				_icon(bottle, center + offset)
		else:
			_icon(id, center)


# All nine source tiles include transparent outer margins. Keep the corner
# tiles at a fixed size and stretch only the straight edges and center.
func _frame(center: Vector2, lines: Array[String], bubble := false) -> void:
	var font := ThemeDB.fallback_font
	var corner := roundf(100.0 * frame_scale)
	var line_height := ceilf(font.get_height(font_size)) + 5
	var width := 0.0
	var wrapped: Array[String] = []
	for line in lines:
		var row := ""
		for character in line:
			if character == "\n" or font.get_string_size(row+character,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x > max_text_width:
				wrapped.append(row)
				row = ""
			if character != "\n":
				row += character
		wrapped.append(row)
	lines = wrapped
	for line in lines:
		width = maxf(width,font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x)
	var middle := Vector2(maxf(width,corner),maxf(6,lines.size()*line_height-corner*0.55)).ceil()
	if game:
		var limit: Vector2 = game.HALF - middle * 0.5 - Vector2.ONE * corner * 0.6
		center = center.clamp(-limit.max(Vector2.ZERO), limit.max(Vector2.ZERO))
	var origin := (center - middle*0.5).round()
	var xs := [origin.x-corner,origin.x,origin.x+middle.x,origin.x+middle.x+corner]
	var ys := [origin.y-corner,origin.y,origin.y+middle.y,origin.y+middle.y+corner]
	for y in 3:
		for x in 3:
			var extent := Vector2(xs[x+1]-xs[x], ys[y+1]-ys[y])
			var index := y*3+x
			dialogue.draw_texture_rect_region(FRAME[index],Rect2(Vector2(xs[x],ys[y]),extent),DialogueFrame.tile_region(index))
	if bubble:
		dialogue.draw_texture_rect(TAIL,Rect2(center.x-corner*0.5,ys[2],corner,corner),false)
	for i in lines.size():
		var baseline := center.y + (i-lines.size()*0.5)*line_height + font.get_ascent(font_size)+2
		dialogue.draw_string(font,Vector2(origin.x,baseline),lines[i],HORIZONTAL_ALIGNMENT_CENTER,middle.x,font_size,ink)


func _draw_dialogue() -> void:
	var font := ThemeDB.fallback_font
	for id in stands:
		if game and id in game.player.inventory:
			continue
		var price: int = game.price(id) if game else PREVIEW_PRICES[id]
		var label := str(price)
		var extent := CHEESE.get_size() * price_icon_size / maxf(CHEESE.get_width(), CHEESE.get_height())
		var text_width := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, price_size).x
		var center: Vector2 = stands[id].position + Vector2(0, price_offset)
		var left := center.x - (extent.x + 8.0 + text_width) * 0.5
		dialogue.draw_texture_rect(CHEESE, Rect2(Vector2(left, center.y - extent.y * 0.5), extent), false)
		var pos := Vector2(left + extent.x + 8.0, center.y + (font.get_ascent(price_size) - font.get_descent(price_size)) * 0.5)
		dialogue.draw_string_outline(font,pos,label,HORIZONTAL_ALIGNMENT_LEFT,-1,price_size,9,Color("492232"))
		dialogue.draw_string(font,pos,label,HORIZONTAL_ALIGNMENT_LEFT,-1,price_size,price_color)
	var speech := greeting
	if game:
		speech = reply if reply_left > 0 else browse
	$EditableDialogue/Text.text = speech
	if selected == 0 or not game:
		return
	var title: String = "爱心" if selected == -2 else game.catalog[selected].title
	var description: String = "恢复 %d 点生命" % game.heal_amount if selected == -2 else game.catalog[selected].description
	var action := _reason(selected)
	if action.is_empty():
		action = "碰到即可购买"
	_frame(stands[selected].position + info_offset,[title,description,action])
