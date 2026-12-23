extends AudioStreamPlayer

## 开场菜单的背景音乐。
@export var menu_music: AudioStream
## 游戏关卡的背景音乐。未设置时沿用菜单音乐。
@export var gameplay_music: AudioStream
## Boss 房的背景音乐，留空时沿用普通关卡音乐。
@export var boss_music: AudioStream
## 商店房的背景音乐，留空时沿用普通关卡音乐。
@export var shop_music: AudioStream

var transition_gain: float = 1.0:
	set(value):
		transition_gain = clampf(value, 0.0, 1.0)
		volume_db = linear_to_db(maxf(transition_gain, 0.0001))


func _ready() -> void:
	finished.connect(_on_music_finished)


func play_menu_music() -> void:
	_play_track(menu_music)


func play_gameplay_music() -> void:
	_play_track(gameplay_music if gameplay_music else menu_music)


func play_boss_music() -> void:
	if boss_music:
		_play_track(boss_music)
	else:
		play_gameplay_music()


func play_shop_music() -> void:
	if shop_music:
		_play_track(shop_music)
	else:
		play_gameplay_music()


func _play_track(track: AudioStream) -> void:
	if track == null:
		return
	if stream == track and playing:
		return
	stream = track
	play()


func _on_music_finished() -> void:
	if stream:
		play()


func _exit_tree() -> void:
	stop()
