extends Control

const TILES := [
	preload("res://asset/frame/frame_left_top.png"), preload("res://asset/frame/frame_top.png"), preload("res://asset/frame/frame_right_top.png"),
	preload("res://asset/frame/frame_left.png"), preload("res://asset/frame/frame_fill.png"), preload("res://asset/frame/frame_right.png"),
	preload("res://asset/frame/frame_left_bottom.png"), preload("res://asset/frame/frame_bottom.png"), preload("res://asset/frame/frame_right_bottom.png")
]

@export var corner_size := 24.0
static var regions: Array[Rect2] = []

static func tile_region(index: int) -> Rect2:
	if regions.is_empty():
		for tile in TILES:
			var image: Image = tile.get_image()
			if image.is_compressed():
				image.decompress()
			regions.append(Rect2(image.get_used_rect()))
	return regions[index]

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)

func _draw() -> void:
	var corner := floorf(minf(corner_size, minf(size.x, size.y) * 0.5))
	var xs := [0.0, corner, size.x - corner, size.x]
	var ys := [0.0, corner, size.y - corner, size.y]
	for y in 3:
		for x in 3:
			var index := y*3+x
			draw_texture_rect_region(TILES[index], Rect2(Vector2(xs[x],ys[y]), Vector2(xs[x+1]-xs[x],ys[y+1]-ys[y])), tile_region(index))
