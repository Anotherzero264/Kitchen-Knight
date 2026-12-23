extends Node2D

## 奖励袋里蹦出来的提示老鼠，复用商店的对话气泡。
@export_group("Dialogue")
## 气泡里显示的文字，可在检查器里直接修改。
@export_multiline var tip_text := "用鼠标滚轮切换武器！":
	set(value):
		tip_text = value
		if is_node_ready():
			_refresh_text()
@export_range(20, 48) var font_size := 40
@export var ink := Color("50245a")

@onready var mouse: Sprite2D = $Mouse
@onready var dialogue: Node2D = $EditableDialogue
@onready var label: Label = $EditableDialogue/Text
@onready var shadow: Sprite2D = $GroundShadow
var shadow_alpha := 0.38


func _ready() -> void:
	shadow_alpha = shadow.modulate.a
	_refresh_text()
	dialogue.visible = false


func _process(_delta: float) -> void:
	if not visible:
		return
	var player := get_tree().get_first_node_in_group(&"player") as Node2D
	if player:
		mouse.flip_h = player.global_position.x > global_position.x


func _refresh_text() -> void:
	label.text = tip_text
	label.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", ink)


## 飞行时的表现：lift 为离地高度，tilt 为身体倾斜，shadow_fade 为阴影透明度倍率。
func set_flight(lift: float, tilt: float, shadow_fade: float) -> void:
	mouse.position.y = -lift
	mouse.rotation = tilt
	shadow.modulate.a = shadow_alpha * shadow_fade


func reset_bubble() -> void:
	dialogue.visible = false


func begin_tip(play_voice := true) -> void:
	if play_voice and not dialogue.visible:
		GameAudio.play_sound("店主说话")
	_refresh_text()
	dialogue.visible = true
