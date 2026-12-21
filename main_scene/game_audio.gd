extends Node

const FILE := "user://kitchen_settings.cfg"
const BUSES := [&"Master", &"Music", &"SFX"]
@export_range(-40.0, 0.0) var gain_db := -13.0
@export_range(2, 32) var voices := 10
@export var sounds: Dictionary[String, AudioStream] = {
	"confirm": null, "pickup": null, "attack": null, "hurt": null,
	"hit": null, "death": null, "clear": null, "buy": null
}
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
	var tones := {"confirm": 520, "pickup": 930, "attack": 190, "hurt": 115,
		"hit": 140, "death": 105, "clear": 640, "buy": 780}
	for key in tones:
		if sounds.get(key) == null:
			sounds[key] = _tone(tones[key], key in ["clear","buy","pickup"])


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


func play_sound(key: String) -> void:
	if channels.is_empty() or not sounds.get(key):
		return
	var channel := channels[cursor]
	cursor = (cursor + 1) % channels.size()
	channel.stream = sounds[key]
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
