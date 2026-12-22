extends Node2D

const UPRIGHT := preload("res://asset/weapon/bread_01.png")
const FLAT := preload("res://asset/weapon/bread_02.png")
const SHADOW := preload("res://main_scene/ground_shadow.tscn")

var player: CharacterBody2D
var pickup_radius: float
var landed := false
var reload_left: float
var fade_seconds: float


func launch(source: CharacterBody2D, destination: Vector2, duration: float, radius: float) -> void:
	player = source
	pickup_radius = radius
	var shadow := SHADOW.instantiate() as Sprite2D
	shadow.scale = Vector2(0.95, 0.32)
	add_child(shadow)
	var slice := Sprite2D.new()
	slice.texture = UPRIGHT
	slice.offset = Vector2(-13, 0)
	slice.z_index = 22
	add_child(slice)
	var start := global_position
	var flight := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	flight.tween_method(func(t: float):
		global_position = start.lerp(destination, t)
		var height := 4.0 * t * (1.0 - t)
		slice.position.y = -110.0 * height
		slice.rotation = TAU * t
		shadow.modulate.a = 0.28 - 0.18 * height
	, 0.0, 1.0, duration)
	await flight.finished
	slice.texture = FLAT
	slice.offset = Vector2.ZERO
	slice.rotation = 0.0
	slice.z_index = 0
	landed = true
	GameAudio.play_sound("面包落地")


func _physics_process(delta: float) -> void:
	reload_left -= delta
	if not landed:
		return
	if not is_instance_valid(player) or player.loose_toast != self:
		queue_free()
		return
	if global_position.distance_to(player.global_position) <= pickup_radius:
		GameAudio.play_sound("捡回面包")
		player.loose_toast = null
		queue_free()
	elif reload_left <= 0.0:
		GameAudio.play_sound("面包自动恢复")
		player.loose_toast = null
		set_physics_process(false)
		add_to_group(&"fading_toast")
		var fade := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		fade.tween_property(self, "modulate:a", 0.0, fade_seconds)
		fade.tween_callback(queue_free)
