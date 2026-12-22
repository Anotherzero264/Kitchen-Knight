extends Control

signal settings_requested

const GAME_SCENE := "res://main_scene/rooms.tscn"

@export_group("Button Animation")
@export_range(1.0, 1.3, 0.01) var hover_scale := 1.08
@export_range(0.7, 1.0, 0.01) var pressed_scale := 0.92
@export_range(0.05, 0.5, 0.01) var bounce_duration := 0.22

@export_group("Screen Transition")
@export_range(0.1, 2.0, 0.05) var fade_duration := 0.45

@onready var start_button: TextureButton = $StartButton
@onready var buttons: Array[TextureButton] = [$StartButton, $SettingsButton, $QuitButton]
@onready var settings_panel: Control = $SettingsPanel

var button_tweens: Dictionary = {}
var base_scales: Dictionary = {}
var transitioning := false


func _ready() -> void:
	BackgroundMusic.play_menu_music()
	for button in buttons:
		base_scales[button] = button.scale
		button.mouse_entered.connect(GameAudio.play_sound.bind("按钮悬停", "", 60))
		if button != $SettingsButton:
			button.pressed.connect(GameAudio.play_sound.bind("开始游戏" if button == start_button else "退出游戏", "按钮确认"))
		button.pivot_offset = button.size * 0.5
		button.resized.connect(func(): button.pivot_offset = button.size * 0.5)
		button.mouse_entered.connect(_update_button.bind(button))
		button.mouse_exited.connect(_update_button.bind(button))
		button.button_down.connect(_animate_button.bind(button, pressed_scale, false))
		button.button_up.connect(_update_button.bind(button))
	start_button.grab_focus()
	settings_panel.closed.connect(_on_settings_closed)


func _update_button(button: TextureButton) -> void:
	var target := pressed_scale if button.button_pressed else (hover_scale if button.is_hovered() else 1.0)
	_animate_button(button, target, true)


func _animate_button(button: TextureButton, factor: float, bounce: bool) -> void:
	if button_tweens.has(button):
		button_tweens[button].kill()
	var tween := create_tween()
	button_tweens[button] = tween
	tween.set_ease(Tween.EASE_OUT)
	tween.set_trans(Tween.TRANS_BACK if bounce else Tween.TRANS_QUAD)
	tween.tween_property(button, "scale", base_scales[button] * factor, bounce_duration if bounce else 0.09)


func _fade_to_black() -> CanvasLayer:
	transitioning = true
	for button in buttons:
		button.disabled = true
	var overlay := CanvasLayer.new()
	overlay.layer = 100
	get_tree().root.add_child(overlay)
	var black := ColorRect.new()
	overlay.add_child(black)
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	black.color = Color(0, 0, 0, 0)
	black.mouse_filter = Control.MOUSE_FILTER_STOP
	var tween := overlay.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(black, "color:a", 1.0, fade_duration)
	tween.parallel().tween_property(BackgroundMusic, "transition_gain", 0.0, fade_duration)
	await tween.finished
	return overlay


func _fade_from_black(overlay: CanvasLayer) -> void:
	var tween := overlay.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(overlay.get_child(0), "color:a", 0.0, fade_duration)
	tween.parallel().tween_property(BackgroundMusic, "transition_gain", 1.0, fade_duration)
	tween.tween_callback(overlay.queue_free)


func _on_start_pressed() -> void:
	if transitioning:
		return
	var overlay := await _fade_to_black()
	var tree := get_tree()
	var error := tree.change_scene_to_file(GAME_SCENE)
	# The overlay belongs to the root, so its fade survives the menu being freed.
	_fade_from_black(overlay)
	if error != OK:
		transitioning = false
		for button in buttons:
			button.disabled = false


func _on_settings_pressed() -> void:
	if transitioning:
		return
	transitioning = true
	for button in buttons:
		button.disabled = true
	settings_panel.open()
	settings_requested.emit()


func _on_settings_closed() -> void:
	transitioning = false
	for button in buttons:
		button.disabled = false
		_update_button(button)
	$SettingsButton.grab_focus()


func _on_quit_pressed() -> void:
	if transitioning:
		return
	await _fade_to_black()
	get_tree().quit()
