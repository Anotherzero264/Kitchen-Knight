extends CanvasLayer

## Boss 房首次进入时的「大乱斗参战」式闪屏演出。
## 文字、配色、时长和鱼贴图都可以在检查器里直接调整。

signal finished

@export_group("Text")
## Boss 名字，例如「好吃的鱼」。
@export var boss_name := "好吃的鱼"
## 名字后面的大字。
@export var splash_text := "参战！"
## 顶部的小字标语。
@export var subtitle := "NEW CHALLENGER APPROACHING!"
## 播完后等待玩家按键继续时显示的提示，留空则不显示。
@export var continue_prompt := "按任意键继续"
## 留空时自动使用系统里的粗体中文字体（微软雅黑 / 黑体等）。
@export var splash_font: Font

@export_group("Look")
@export var fish_texture: Texture2D = preload("res://asset/character/enemy/fish/fish_sauce_0001.png")
## 贴图里鱼所在的区域（原图右侧有大片透明留白）。
@export var fish_region := Rect2(0, 80, 265, 675)
@export var ink_color := Color("2b1435")
@export var accent_color := Color("ee6a3a")
@export var highlight_color := Color("ffd35a")
@export var paper_color := Color("fff1cf")
@export_range(80, 400, 1) var splash_size := 230
@export_range(60, 300, 1) var name_size := 120
@export_range(16, 80, 1) var subtitle_size := 34
@export_range(18, 72, 1) var prompt_size := 42
@export_range(0.4, 1.6, 0.01) var fish_scale := 1.0

@export_group("Timing")
## 文字砸下来的时刻（秒）。
@export_range(0.0, 2.0, 0.01) var stamp_time := 0.42
## 完整演出播放到这里所需的时间（秒），之后停在画面上等待玩家按键。
@export_range(0.5, 6.0, 0.05) var hold_seconds := 2.3
## 玩家按键后淡出的时长（秒）。
@export_range(0.05, 1.5, 0.01) var exit_seconds := 0.32

const FISH_BASE_HEIGHT := 830.0

var playing := false
var canvas: Control
var _time := 0.0
var _exit_elapsed := 0.0
var _wait_elapsed := 0.0
var _waiting := false
var _exiting := false
var _font: Font


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 90
	visible = false
	set_process(false)
	canvas = Control.new()
	canvas.name = "SplashCanvas"
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(canvas)
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.draw.connect(_paint.bind(canvas))
	_font = _resolve_font()


func _resolve_font() -> Font:
	if splash_font:
		return splash_font
	var system := SystemFont.new()
	system.font_names = PackedStringArray([
		"Microsoft YaHei", "Microsoft YaHei UI", "SimHei", "Noto Sans CJK SC",
		"PingFang SC", "Hiragino Sans GB", "Arial Black", "Arial", "sans-serif",
	])
	system.font_weight = 800
	system.allow_system_fallback = true
	var probe := splash_text if not splash_text.is_empty() else boss_name
	if probe.is_empty() or system.has_char(probe.unicode_at(0)):
		return system
	return ThemeDB.fallback_font


## 播放整段演出；播完停在画面上，等玩家按键后才淡出并发出 finished。
func play() -> void:
	if playing:
		return
	playing = true
	_time = 0.0
	_exit_elapsed = 0.0
	_wait_elapsed = 0.0
	_waiting = false
	_exiting = false
	visible = true
	canvas.modulate = Color.WHITE
	set_process(true)
	canvas.queue_redraw()
	await finished


## 演出不能跳过；保留空方法以兼容旧调用。
func skip() -> void:
	pass


func _unhandled_input(event: InputEvent) -> void:
	if not playing or _exiting:
		return
	var pressed := false
	if event is InputEventKey:
		pressed = event.pressed and not event.echo
	elif event is InputEventMouseButton:
		pressed = event.pressed
	elif event is InputEventJoypadButton:
		pressed = event.pressed
	if not pressed:
		return
	get_viewport().set_input_as_handled()
	# 播放中按下的键一律吞掉，只有完整播完进入等待后才继续。
	if _waiting:
		_begin_exit()


func _begin_exit() -> void:
	if _exiting or not _waiting:
		return
	_exiting = true
	_waiting = false
	_exit_elapsed = 0.0


func _finish() -> void:
	playing = false
	_exiting = false
	_waiting = false
	_wait_elapsed = 0.0
	visible = false
	set_process(false)
	canvas.modulate = Color.WHITE
	canvas.queue_redraw()
	finished.emit()


func _process(delta: float) -> void:
	if not playing:
		return
	if _exiting:
		_exit_elapsed += delta
		var p := clampf(_exit_elapsed / maxf(exit_seconds, 0.001), 0.0, 1.0)
		canvas.modulate = Color(1, 1, 1, 1.0 - p * p)
		if _exit_elapsed >= exit_seconds:
			_finish()
			return
	else:
		_time += delta
		if not _waiting and _time >= hold_seconds:
			_waiting = true
			_wait_elapsed = 0.0
		elif _waiting:
			_wait_elapsed += delta
	canvas.queue_redraw()


func _ease_out_cubic(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return 1.0 - pow(1.0 - x, 3.0)


func _ease_in_cubic(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * x * x


func _ease_out_back(x: float, s := 1.70158) -> float:
	x = clampf(x, 0.0, 1.0)
	var y := x - 1.0
	return 1.0 + (s + 1.0) * y * y * y + s * y * y


## 画一行带墨线描边和硬投影的粗体字，围绕 pivot 中心缩放与旋转。
func _stamp(target: Control, origin: Vector2, pivot: Vector2, rotation: float, scale_now: float, text: String, font_size: float, fill: Color, alpha := 1.0) -> void:
	if text.is_empty() or alpha <= 0.0:
		return
	var pixel_size := int(round(font_size))
	var text_size := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixel_size)
	var weight := maxf(6.0, font_size * 0.085)
	var shadow_offset := Vector2(font_size * 0.06, font_size * 0.075)
	var pos := Vector2(-text_size.x * 0.5, text_size.y * 0.32)
	target.draw_set_transform(origin + pivot, rotation, Vector2(scale_now, scale_now))
	# 硬投影
	var shadow_color := Color(accent_color.darkened(0.28), alpha)
	target.draw_string_outline(_font, pos + shadow_offset, text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixel_size, int(weight * 1.5), shadow_color)
	target.draw_string(_font, pos + shadow_offset, text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixel_size, shadow_color)
	# 墨色描边 + 主色填充
	target.draw_string_outline(_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixel_size, int(weight), Color(ink_color, alpha))
	target.draw_string(_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixel_size, Color(fill, alpha))
	target.draw_set_transform(origin, 0.0, Vector2.ONE)


func _paint(target: Control) -> void:
	if not playing:
		return
	var view := target.size
	if view.x <= 0.0 or view.y <= 0.0:
		return
	var w := view.x
	var h := view.y
	var k := minf(w / 1920.0, h / 1080.0)
	var t := _time
	var after := t - stamp_time
	var exit_p := clampf(_exit_elapsed / maxf(exit_seconds, 0.001), 0.0, 1.0) if _exiting else 0.0
	var slide := Vector2(-w * 0.32, -h * 0.06) * _ease_in_cubic(exit_p)

	var shake := Vector2.ZERO
	if after >= 0.0 and after < 0.34:
		var amp := (1.0 - after / 0.34) * 24.0 * k
		shake = Vector2(sin(after * 112.0), cos(after * 84.0)) * amp
	var origin := shake + slide

	# —— 底色与斜条纹 ——
	target.draw_set_transform(origin, 0.0, Vector2.ONE)
	target.draw_rect(Rect2(-w * 0.6, -h * 0.3, w * 2.2, h * 1.6), ink_color)
	var stripe_color := ink_color.lightened(0.075)
	var shift := fmod(t * 110.0 * k, 190.0 * k)
	for i in range(-2, 14):
		var sx := i * 190.0 * k + shift
		target.draw_polygon(PackedVector2Array([
			Vector2(sx, 0.0), Vector2(sx + 72.0 * k, 0.0),
			Vector2(sx + 72.0 * k - h * 0.42, h), Vector2(sx - h * 0.42, h),
		]), PackedColorArray([stripe_color]))

	# —— 左侧半调圆点装饰 ——
	var dots_alpha := 0.12 * _ease_out_cubic(clampf(t / 0.25, 0.0, 1.0))
	for row in 7:
		for col in 11 - row:
			var dot := Vector2(w * 0.045 + col * 28.0 * k, h * 0.80 + row * 26.0 * k)
			if dot.x < w * 0.42:
				target.draw_circle(dot, (3.5 + row * 0.9) * k, Color(highlight_color, dots_alpha))

	# —— 右侧珊瑚色斜切色块 + 黄色斜线 ——
	var panel_p := _ease_out_cubic(clampf((t - 0.02) / 0.26, 0.0, 1.0))
	if panel_p > 0.0:
		var dx := (1.0 - panel_p) * w * 0.75
		var edge_top := Vector2(w * 0.47 + dx, -h * 0.1)
		var edge_bottom := Vector2(w * 0.15 + dx, h * 1.1)
		target.draw_polygon(PackedVector2Array([
			edge_top, Vector2(w * 1.7 + dx, -h * 0.1),
			Vector2(w * 1.7 + dx, h * 1.1), edge_bottom,
		]), PackedColorArray([accent_color]))
		var band_shift := Vector2(w * 0.31, 0.0)
		target.draw_polygon(PackedVector2Array([
			edge_top + band_shift, edge_top + band_shift + Vector2(w * 0.045, 0.0),
			edge_bottom + band_shift + Vector2(w * 0.045, 0.0), edge_bottom + band_shift,
		]), PackedColorArray([accent_color.darkened(0.12)]))
		target.draw_line(edge_top, edge_bottom, highlight_color, 32.0 * k, true)
		target.draw_line(edge_top + Vector2(-27.0 * k, 0.0), edge_bottom + Vector2(-27.0 * k, 0.0), paper_color, 8.0 * k, true)

	# —— 入场放射线 ——
	if t < 0.85:
		var burst := clampf(t / 0.55, 0.0, 1.0)
		var line_alpha := (1.0 - burst) * 0.55
		if line_alpha > 0.01:
			var center := Vector2(w * 0.70, h * 0.48)
			for i in 40:
				var ang := TAU * float(i) / 40.0 + 0.33
				var inner := lerpf(110.0 * k, 950.0 * k, _ease_out_cubic(burst))
				var outer := inner + (170.0 + 280.0 * fmod(float(i) * 0.37, 1.0)) * k
				var width := (3.0 + 5.0 * fmod(float(i) * 0.61, 1.0)) * k
				target.draw_line(center + Vector2.from_angle(ang) * inner, center + Vector2.from_angle(ang) * outer, Color(paper_color, line_alpha), width, true)

	# —— 砸字时的冲击环 ——
	if after >= 0.0 and after < 0.5:
		var ring := after / 0.5
		var ring_center := Vector2(w * 0.70, h * 0.48)
		var ring_radius := lerpf(120.0, 820.0, _ease_out_cubic(ring)) * k
		target.draw_arc(ring_center, ring_radius, 0.0, TAU, 64, Color(paper_color, (1.0 - ring) * 0.8), 16.0 * k * (1.0 - ring * 0.55), true)
		target.draw_arc(ring_center, ring_radius * 0.72, 0.0, TAU, 64, Color(highlight_color, (1.0 - ring) * 0.75), 8.0 * k, true)

	# —— 鱼登场 ——
	if t > 0.08:
		var fish_p := _ease_out_back(clampf((t - 0.08) / 0.36, 0.0, 1.0), 1.25)
		var fish_h := FISH_BASE_HEIGHT * k * fish_scale
		var region := fish_region
		var fish_w := fish_h * (region.size.x / maxf(1.0, region.size.y))
		var clamped_p := clampf(fish_p, 0.0, 1.15)
		var fish_center := Vector2(w * 0.715 + (1.0 - clamped_p) * 620.0 * k, h * 0.50)
		var fish_rotation := lerpf(0.42, -0.16, clampf(fish_p, -0.2, 1.05))
		var fish_zoom := lerpf(1.22, 1.0, clampf(fish_p, 0.0, 1.0))
		target.draw_set_transform(origin + fish_center + Vector2(44.0, 40.0) * k, fish_rotation, Vector2(fish_zoom, fish_zoom))
		target.draw_texture_rect_region(fish_texture, Rect2(-fish_w * 0.5, -fish_h * 0.5, fish_w, fish_h), region, Color(ink_color.darkened(0.3), 0.62))
		target.draw_set_transform(origin + fish_center, fish_rotation, Vector2(fish_zoom, fish_zoom))
		target.draw_texture_rect_region(fish_texture, Rect2(-fish_w * 0.5, -fish_h * 0.5, fish_w, fish_h), region)
		target.draw_set_transform(origin, 0.0, Vector2.ONE)

	# —— 文字 ——
	var left_x := w * 0.07
	var sub_p := _ease_out_cubic(clampf((t - 0.10) / 0.24, 0.0, 1.0))
	if sub_p > 0.0 and not subtitle.is_empty():
		var sub_size := int(round(subtitle_size * k))
		var sub_x := left_x - (1.0 - sub_p) * 70.0 * k
		var sub_y := h * 0.265
		target.draw_string_outline(_font, Vector2(sub_x, sub_y), subtitle, HORIZONTAL_ALIGNMENT_LEFT, -1, sub_size, max(4, int(5.0 * k)), Color(ink_color, sub_p))
		target.draw_string(_font, Vector2(sub_x, sub_y), subtitle, HORIZONTAL_ALIGNMENT_LEFT, -1, sub_size, Color(highlight_color, sub_p))

	if after >= 0.0:
		var stamp_p := clampf(after / 0.20, 0.0, 1.0)
		var text_scale := lerpf(2.3, 1.0, _ease_out_back(stamp_p, 2.4))
		var text_alpha := clampf(after / 0.05, 0.0, 1.0)
		var name_px := name_size * k
		var name_w := _font.get_string_size(boss_name, HORIZONTAL_ALIGNMENT_LEFT, -1, int(round(name_px))).x
		_stamp(target, origin, Vector2(left_x + name_w * 0.5, h * 0.395), -0.025, text_scale, boss_name, name_px, paper_color, text_alpha)
		var splash_px := splash_size * k
		var splash_w := _font.get_string_size(splash_text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(round(splash_px))).x
		_stamp(target, origin, Vector2(left_x + splash_w * 0.5, h * 0.625), -0.055, text_scale, splash_text, splash_px, highlight_color, text_alpha)

	# —— 播完后等待按键 ——
	if _waiting and not continue_prompt.is_empty():
		var appear := clampf(_wait_elapsed / 0.20, 0.0, 1.0)
		var pulse := 0.70 + 0.30 * (0.5 + 0.5 * cos(_wait_elapsed * 4.2))
		var prompt_alpha := appear * pulse
		var prompt_px := int(round(prompt_size * k))
		var prompt_text_size := _font.get_string_size(continue_prompt, HORIZONTAL_ALIGNMENT_LEFT, -1, prompt_px)
		var prompt_pad := Vector2(24.0, 12.0) * k
		var prompt_box := Rect2(
			Vector2((w - prompt_text_size.x) * 0.5 - prompt_pad.x, h * 0.94 - prompt_text_size.y * 0.5 - prompt_pad.y),
			prompt_text_size + prompt_pad * 2.0)
		target.draw_rect(prompt_box, Color(ink_color, 0.86 * appear))
		target.draw_rect(prompt_box, Color(highlight_color, 0.55 * appear), false, maxf(2.0, 2.5 * k))
		var prompt_pos := Vector2(prompt_box.position.x + prompt_pad.x, prompt_box.position.y + prompt_pad.y + _font.get_ascent(prompt_px))
		target.draw_string_outline(_font, prompt_pos, continue_prompt, HORIZONTAL_ALIGNMENT_LEFT, -1, prompt_px, max(4, int(round(3.0 * k))), Color(ink_color, prompt_alpha))
		target.draw_string(_font, prompt_pos, continue_prompt, HORIZONTAL_ALIGNMENT_LEFT, -1, prompt_px, Color(highlight_color, prompt_alpha))

	# —— 砸字瞬间的白闪 ——
	if after >= 0.0 and after < 0.2:
		var flash := 1.0 - after / 0.2
		target.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		target.draw_rect(Rect2(0.0, 0.0, w, h), Color(1.0, 0.97, 0.88, 0.72 * flash * flash))

	target.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
