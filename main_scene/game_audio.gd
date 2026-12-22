extends Node

const FILE := "user://kitchen_settings.cfg"
const BUSES := [&"Master", &"Music", &"SFX"]
@export_range(-40.0, 0.0) var gain_db := -13.0
@export_range(2, 32) var voices := 10
## 关闭后，未配置的通用音效保持静音。专用音效留空时仍会优先使用已配置的通用音效。
@export var use_placeholder_tones := true
@export_group("通用与回退")
@export var 按钮确认: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 按钮确认音量 := 100.0
@export var 拾取物品: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 拾取物品音量 := 100.0
@export var 武器攻击: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 武器攻击音量 := 100.0
@export var 敌人受击: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 敌人受击音量 := 100.0
@export var 敌人死亡: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 敌人死亡音量 := 100.0

@export_group("菜单与设置")
@export var 按钮悬停: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 按钮悬停音量 := 100.0
@export var 开始游戏: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 开始游戏音量 := 100.0
@export var 退出游戏: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 退出游戏音量 := 100.0
@export var 打开设置: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 打开设置音量 := 100.0
@export var 关闭设置: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 关闭设置音量 := 100.0
@export var 应用设置: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 应用设置音量 := 100.0
@export var 调整滑条: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 调整滑条音量 := 100.0
@export var 暂停游戏: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 暂停游戏音量 := 100.0
@export var 继续游戏: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 继续游戏音量 := 100.0
@export var 重新开始: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 重新开始音量 := 100.0
@export var 返回主菜单: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 返回主菜单音量 := 100.0
@export var 挑战成功: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 挑战成功音量 := 100.0
@export var 挑战失败: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 挑战失败音量 := 100.0

@export_group("玩家")
@export var 玩家脚步: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 玩家脚步音量 := 100.0
@export var 玩家受伤: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 玩家受伤音量 := 100.0
@export var 玩家被减速: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 玩家被减速音量 := 100.0
@export var 玩家死亡: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 玩家死亡音量 := 100.0
@export var 切换武器: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 切换武器音量 := 100.0
@export var 踩入酱汁: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 踩入酱汁音量 := 100.0
@export var 离开酱汁: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 离开酱汁音量 := 100.0

@export_group("菜刀与调料")
@export var 菜刀挥砍: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 菜刀挥砍音量 := 100.0
@export var 菜刀命中: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 菜刀命中音量 := 100.0
@export var 升级菜刀挥砍: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 升级菜刀挥砍音量 := 100.0
@export var 升级菜刀命中: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 升级菜刀命中音量 := 100.0
@export var 番茄酱发射: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 番茄酱发射音量 := 100.0
@export var 芥末酱发射: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 芥末酱发射音量 := 100.0
@export var 蛋黄酱发射: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 蛋黄酱发射音量 := 100.0
@export var 酱汁命中: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 酱汁命中音量 := 100.0
@export var 酱汁撞墙: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 酱汁撞墙音量 := 100.0
@export var 撒胡椒粉: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 撒胡椒粉音量 := 100.0
@export var 胡椒消散: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 胡椒消散音量 := 100.0

@export_group("加特林")
@export var 加特林启动: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 加特林启动音量 := 100.0
@export var 加特林射击: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 加特林射击音量 := 100.0
@export var 加特林停转: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 加特林停转音量 := 100.0

@export_group("烤面包机")
@export var 面包机起甩: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 面包机起甩音量 := 100.0
@export var 面包机松手: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 面包机松手音量 := 100.0
@export var 面包机命中: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 面包机命中音量 := 100.0
@export var 面包机撞墙: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 面包机撞墙音量 := 100.0
@export var 弹出面包: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 弹出面包音量 := 100.0
@export var 面包落地: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 面包落地音量 := 100.0
@export var 捡回面包: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 捡回面包音量 := 100.0
@export var 面包自动恢复: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 面包自动恢复音量 := 100.0

@export_group("敌人")
@export var 敌人着火: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 敌人着火音量 := 100.0
@export var 敌人灼烧跳伤: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 敌人灼烧跳伤音量 := 100.0
@export var 敌人被减速: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 敌人被减速音量 := 100.0
@export var 史莱姆移动: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 史莱姆移动音量 := 100.0
@export var 薄荷史莱姆移动: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 薄荷史莱姆移动音量 := 100.0
@export var 汉堡移动: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 汉堡移动音量 := 100.0
@export var 泡泡糖机移动: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 泡泡糖机移动音量 := 100.0
@export var 史莱姆受击: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 史莱姆受击音量 := 100.0
@export var 史莱姆死亡: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 史莱姆死亡音量 := 100.0
@export var 薄荷史莱姆受击: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 薄荷史莱姆受击音量 := 100.0
@export var 薄荷史莱姆死亡: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 薄荷史莱姆死亡音量 := 100.0
@export var 薄荷冲刺: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 薄荷冲刺音量 := 100.0
@export var 薄荷碰撞反弹: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 薄荷碰撞反弹音量 := 100.0
@export var 汉堡受击: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 汉堡受击音量 := 100.0
@export var 汉堡死亡: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 汉堡死亡音量 := 100.0
@export var 汉堡咬合: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 汉堡咬合音量 := 100.0
@export var 汉堡吞食: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 汉堡吞食音量 := 100.0
@export var 泡泡糖机受击: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 泡泡糖机受击音量 := 100.0
@export var 泡泡糖机死亡: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 泡泡糖机死亡音量 := 100.0
@export var 泡泡糖机发射: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 泡泡糖机发射音量 := 100.0
@export var 泡泡糖命中: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 泡泡糖命中音量 := 100.0
@export var 泡泡糖撞墙: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 泡泡糖撞墙音量 := 100.0

@export_group("鱼首领")
@export var 鱼出场: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 鱼出场音量 := 100.0
@export var 鱼脚步: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 鱼脚步音量 := 100.0
@export var 鱼受击: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 鱼受击音量 := 100.0
@export var 鱼死亡: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 鱼死亡音量 := 100.0
@export var 鱼冲刺准备: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 鱼冲刺准备音量 := 100.0
@export var 鱼冲刺: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 鱼冲刺音量 := 100.0
@export var 鱼漂移: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 鱼漂移音量 := 100.0
@export var 鱼撞墙: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 鱼撞墙音量 := 100.0
@export var 鱼扑腾: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 鱼扑腾音量 := 100.0
@export var 鱼翻身: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 鱼翻身音量 := 100.0
@export var 鱼起身: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 鱼起身音量 := 100.0
@export var 鱼破盾: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 鱼破盾音量 := 100.0
@export var 鱼恢复小跳: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 鱼恢复小跳音量 := 100.0
@export var 鱼恢复落地: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 鱼恢复落地音量 := 100.0
@export var 鱼恢复拍地: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 鱼恢复拍地音量 := 100.0
@export var 鱼恢复完成: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 鱼恢复完成音量 := 100.0

@export_group("房间与掉落")
@export var 宝箱打开: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 宝箱打开音量 := 100.0
@export var 切换房间: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 切换房间音量 := 100.0
@export var 战斗开始: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 战斗开始音量 := 100.0
@export var 清空房间: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 清空房间音量 := 100.0
@export var 金币掉落: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 金币掉落音量 := 100.0
@export var 爱心掉落: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 爱心掉落音量 := 100.0
@export var 武器掉落: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 武器掉落音量 := 100.0
@export var 拾取金币: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 拾取金币音量 := 100.0
@export var 拾取爱心: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 拾取爱心音量 := 100.0
@export var 拾取武器: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 拾取武器音量 := 100.0

@export_group("商店")
@export var 店主说话: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 店主说话音量 := 100.0
@export var 靠近商品: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 靠近商品音量 := 100.0
@export var 购买成功: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 购买成功音量 := 100.0
@export var 购买失败: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 购买失败音量 := 100.0
@export var 升级菜刀: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 升级菜刀音量 := 100.0
@export var 合成加特林: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 合成加特林音量 := 100.0
@export var 购买回血: AudioStream
@export_range(0.0, 200.0, 1.0, "suffix:%") var 购买回血音量 := 100.0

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
	var volume: float = get(key + "音量") / 100.0
	if not clip and not fallback.is_empty():
		clip = get(fallback) as AudioStream
		# Shared sounds keep their own gain while each action can still be muted.
		if fallback != key:
			volume *= get(fallback + "音量") / 100.0
	if not clip and use_placeholder_tones:
		clip = placeholders.get(fallback if not fallback.is_empty() else key)
	if not clip or volume <= 0.0:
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
	channel.volume_db = gain_db + linear_to_db(volume)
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
