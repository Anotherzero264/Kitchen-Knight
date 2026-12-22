extends Control

signal closed

@export_range(0.1, 1.0, 0.01) var slide_duration := 0.38
@export_range(0.1, 1.0, 0.01) var close_duration := 0.25

@onready var volume_slider: HSlider = $Panel/VolumeSlider
@onready var music_slider: HSlider = $Panel/MusicSlider
@onready var sfx_slider: HSlider = $Panel/SfxSlider
@onready var window_mode: HSlider = $Panel/WindowMode
@onready var resolution: HSlider = $Panel/Resolution
@onready var window_mode_label: Label = $Panel/WindowModeLabel
@onready var resolution_label: Label = $Panel/ResolutionLabel
@onready var close_button: Button = $Panel/CloseButton
@onready var apply_button: Button = $Panel/ApplyButton
@onready var panel: Control = $Panel
@onready var panel_position: Vector2 = panel.position
var slide_tween: Tween
var closing := false
var resolutions: Array[Vector2i] = [
	Vector2i(960, 540), Vector2i(1280, 720), Vector2i(1600, 900),
	Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3840, 2160)
]
var selected_resolution := Vector2i(1920, 1080)
const WINDOW_MODES: Array[Window.Mode] = [Window.MODE_WINDOWED, Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]
const WINDOW_MODE_NAMES: Array[String] = ["窗口", "无边框全屏", "独占全屏"]


func _ready() -> void:
	_bind_volume(volume_slider, &"Master")
	_bind_volume(music_slider, &"Music")
	_bind_volume(sfx_slider, &"SFX")
	window_mode.max_value = WINDOW_MODES.size() - 1
	window_mode.set_value_no_signal(maxi(0, WINDOW_MODES.find(get_window().mode)))
	_update_window_label(window_mode.value)
	selected_resolution = GameAudio.window_size
	if not resolutions.has(selected_resolution):
		resolutions.append(selected_resolution)
	resolutions.sort()
	resolution.max_value = resolutions.size() - 1
	resolution.set_value_no_signal(resolutions.find(selected_resolution))
	_update_resolution_label(resolution.value)
	resolution.editable = get_window().mode == Window.MODE_WINDOWED
	window_mode.value_changed.connect(_update_window_label)
	resolution.value_changed.connect(_update_resolution_label)
	for button in [close_button, apply_button]:
		button.mouse_entered.connect(GameAudio.play_sound.bind("按钮悬停", "", 60))
	for slider in [volume_slider, music_slider, sfx_slider, window_mode, resolution]:
		slider.value_changed.connect(func(_value): GameAudio.play_sound("调整滑条", "", 65))
	close_button.pressed.connect(close)
	apply_button.pressed.connect(_apply_settings)
	hide()


func open() -> void:
	GameAudio.play_sound("打开设置", "按钮确认")
	if slide_tween:
		slide_tween.kill()
	closing = false
	_bind_volume(volume_slider, &"Master")
	_bind_volume(music_slider, &"Music")
	_bind_volume(sfx_slider, &"SFX")
	window_mode.set_value_no_signal(maxi(0, WINDOW_MODES.find(get_window().mode)))
	resolution.set_value_no_signal(resolutions.find(selected_resolution))
	_update_window_label(window_mode.value)
	_update_resolution_label(resolution.value)
	panel_position = (size - panel.size) * 0.5
	panel.position.y = panel_position.y + size.y
	show()
	slide_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	slide_tween.tween_property(panel, "position:y", panel_position.y, slide_duration)
	window_mode.grab_focus()


func close() -> void:
	if closing:
		return
	closing = true
	GameAudio.play_sound("关闭设置")
	if slide_tween:
		slide_tween.kill()
	slide_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	slide_tween.tween_property(panel, "position:y", panel_position.y + size.y, close_duration)
	await slide_tween.finished
	hide()
	panel.position = panel_position
	closing = false
	closed.emit()


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func _bind_volume(slider: HSlider, bus_name: StringName) -> void:
	var bus := AudioServer.get_bus_index(bus_name)
	if bus < 0:
		return
	slider.set_value_no_signal(db_to_linear(AudioServer.get_bus_volume_db(bus)) * 100.0 if not AudioServer.is_bus_mute(bus) else 0.0)


func _update_window_label(value: float) -> void:
	window_mode_label.text = "窗口模式：" + WINDOW_MODE_NAMES[int(value)]
	resolution.editable = WINDOW_MODES[int(value)] == Window.MODE_WINDOWED


func _update_resolution_label(value: float) -> void:
	var display_size := resolutions[int(value)]
	resolution_label.text = "分辨率：%d × %d" % [display_size.x, display_size.y]


func _apply_settings() -> void:
	selected_resolution = resolutions[int(resolution.value)]
	GameAudio.apply_settings(WINDOW_MODES[int(window_mode.value)], selected_resolution,
		[volume_slider.value, music_slider.value, sfx_slider.value])
	GameAudio.play_sound("应用设置", "按钮确认")
