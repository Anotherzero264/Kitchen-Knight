extends Node

const FILE := "user://kitchen_settings.cfg"
const BUSES := [&"Master", &"Music", &"SFX"]
@export_range(-40.0, 0.0) var gain_db := -13.0
@export_range(2, 32) var voices := 10
## 关闭后，未配置的通用音效保持静音。专用音效留空时仍会优先使用已配置的通用音效。
@export var use_placeholder_tones := true
@export_group("通用与回退")
@export var 按钮确认: AudioStream
@export var 拾取物品: AudioStream
@export var 武器攻击: AudioStream
@export var 敌人受击: AudioStream
@export var 敌人死亡: AudioStream

@export_group("菜单与设置")
@export var 按钮悬停: AudioStream
@export var 开始游戏: AudioStream
@export var 退出游戏: AudioStream
@export var 打开设置: AudioStream
@export var 关闭设置: AudioStream
@export var 应用设置: AudioStream
@export var 调整滑条: AudioStream
@export var 暂停游戏: AudioStream
@export var 继续游戏: AudioStream
@export var 重新开始: AudioStream
@export var 返回主菜单: AudioStream
@export var 挑战成功: AudioStream
@export var 挑战失败: AudioStream

@export_group("玩家")
@export var 玩家脚步: AudioStream
@export var 玩家受伤: AudioStream
@export var 玩家被减速: AudioStream
@export var 玩家死亡: AudioStream
@export var 切换武器: AudioStream
@export var 踩入酱汁: AudioStream
@export var 离开酱汁: AudioStream

@export_group("菜刀与调料")
@export var 菜刀挥砍: AudioStream
@export var 菜刀命中: AudioStream
@export var 升级菜刀挥砍: AudioStream
@export var 升级菜刀命中: AudioStream
@export var 番茄酱发射: AudioStream
@export var 芥末酱发射: AudioStream
@export var 蛋黄酱发射: AudioStream
@export var 酱汁命中: AudioStream
@export var 酱汁撞墙: AudioStream
@export var 撒胡椒粉: AudioStream
@export var 胡椒消散: AudioStream

@export_group("加特林")
@export var 加特林启动: AudioStream
@export var 加特林射击: AudioStream
@export var 加特林停转: AudioStream

@export_group("烤面包机")
@export var 面包机起甩: AudioStream
@export var 面包机松手: AudioStream
@export var 面包机命中: AudioStream
@export var 面包机撞墙: AudioStream
@export var 弹出面包: AudioStream
@export var 面包落地: AudioStream
@export var 捡回面包: AudioStream
@export var 面包自动恢复: AudioStream

@export_group("敌人")
@export var 敌人着火: AudioStream
@export var 敌人灼烧跳伤: AudioStream
@export var 敌人被减速: AudioStream
@export var 史莱姆移动: AudioStream
@export var 薄荷史莱姆移动: AudioStream
@export var 汉堡移动: AudioStream
@export var 泡泡糖机移动: AudioStream
@export var 史莱姆受击: AudioStream
@export var 史莱姆死亡: AudioStream
@export var 薄荷史莱姆受击: AudioStream
@export var 薄荷史莱姆死亡: AudioStream
@export var 薄荷冲刺: AudioStream
@export var 薄荷碰撞反弹: AudioStream
@export var 汉堡受击: AudioStream
@export var 汉堡死亡: AudioStream
@export var 汉堡咬合: AudioStream
@export var 汉堡吞食: AudioStream
@export var 泡泡糖机受击: AudioStream
@export var 泡泡糖机死亡: AudioStream
@export var 泡泡糖机发射: AudioStream
@export var 泡泡糖命中: AudioStream
@export var 泡泡糖撞墙: AudioStream

@export_group("鱼首领")
@export var 鱼出场: AudioStream
@export var 鱼脚步: AudioStream
@export var 鱼受击: AudioStream
@export var 鱼死亡: AudioStream
@export var 鱼冲刺准备: AudioStream
@export var 鱼冲刺: AudioStream
@export var 鱼漂移: AudioStream
@export var 鱼撞墙: AudioStream
@export var 鱼扑腾: AudioStream
@export var 鱼翻身: AudioStream
@export var 鱼起身: AudioStream
@export var 鱼破盾: AudioStream
@export var 鱼恢复小跳: AudioStream
@export var 鱼恢复落地: AudioStream
@export var 鱼恢复拍地: AudioStream
@export var 鱼恢复完成: AudioStream

@export_group("房间与掉落")
@export var 切换房间: AudioStream
@export var 战斗开始: AudioStream
@export var 清空房间: AudioStream
@export var 金币掉落: AudioStream
@export var 爱心掉落: AudioStream
@export var 武器掉落: AudioStream
@export var 拾取金币: AudioStream
@export var 拾取爱心: AudioStream
@export var 拾取武器: AudioStream

@export_group("商店")
@export var 店主说话: AudioStream
@export var 靠近商品: AudioStream
@export var 购买成功: AudioStream
@export var 购买失败: AudioStream
@export var 升级菜刀: AudioStream
@export var 合成加特林: AudioStream
@export var 购买回血: AudioStream

var placeholders := {}
var next_allowed := {}
var window_size: Vector2i
var channels: Array[AudioStreamPlayer] = []
var cursor := 0


func _ready() -> void:
	window_size = get_window().size
	var config := ConfigFile.new()
	if config.load(FILE) == OK:
		apply_settings(config.get_value("display","mode",0), config.get_value("display","size",window_size),
			config.get_value("audio","levels",[100,100,100]), false)
	for i in voices:
		var channel := AudioStreamPlayer.new()
		channel.bus = &"SFX"
		add_child(channel)
		channels.append(channel)
	var tones := {"按钮确认": 520, "拾取物品": 930, "武器攻击": 190, "玩家受伤": 115,
		"敌人受击": 140, "敌人死亡": 105, "清空房间": 640, "购买成功": 780}
	for key in tones:
		placeholders[key] = _tone(tones[key], key in ["清空房间","购买成功","拾取物品"])


func _tone(hz: float, rising: bool) -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.mix_rate = 22050
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	var samples := 3600 if rising else 1800
	var data := PackedByteArray()
	data.resize(samples * 2)
	for i in samples:
		var t := float(i) / samples
		var phase := TAU * hz * i / stream.mix_rate
		var wave := sin(phase * (1.0 + t * (0.32 if rising else -0.38)))
		data.encode_s16(i * 2, int(22000 * wave * minf(t * 24, 1) * pow(1 - t, 2)))
	stream.data = data
	return stream


func play_sound(key: String, fallback := "", cooldown_ms := 0) -> void:
	if channels.is_empty():
		return
	var clip := get(key) as AudioStream
	if not clip and not fallback.is_empty():
		clip = get(fallback) as AudioStream
	if not clip and use_placeholder_tones:
		clip = placeholders.get(fallback if not fallback.is_empty() else key)
	if not clip:
		return
	if cooldown_ms > 0:
		var now := Time.get_ticks_msec()
		if now < next_allowed.get(key, 0):
			return
		next_allowed[key] = now + cooldown_ms
	for i in channels.size():
		if not channels[(cursor + i) % channels.size()].playing:
			cursor = (cursor + i) % channels.size()
			break
	var channel := channels[cursor]
	cursor = (cursor + 1) % channels.size()
	channel.stream = clip
	channel.volume_db = gain_db
	channel.play()


func apply_settings(mode: int, size: Vector2i, levels: Array, save := true) -> void:
	window_size = size
	for i in BUSES.size():
		var bus := AudioServer.get_bus_index(BUSES[i])
		if bus >= 0:
			AudioServer.set_bus_mute(bus, levels[i] <= 0)
			AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(0.0001, levels[i] / 100.0)))
	if DisplayServer.get_name() != "headless":
		get_window().mode = mode as Window.Mode
		if mode == Window.MODE_WINDOWED:
			get_window().size = size
			get_window().move_to_center()
	if save:
		var config := ConfigFile.new()
		config.set_value("display","mode",mode)
		config.set_value("display","size",size)
		config.set_value("audio","levels",levels)
		if config.save(FILE) != OK:
			push_warning("设置保存失败")


func _exit_tree() -> void:
	for channel in channels:
		channel.stop()
