extends Control
## 编排区的小节尺：小节号、拍子刻度（每段开头的刻度长一点）；演奏时正在放的小节号亮起来，播放头的位置画一个小三角。
## 宽度和格子一样（StudioGrid.BAR_W）。

@export var number_color := Color(0.42, 0.447, 0.522)
@export var now_color := Color(0.224, 0.835, 1)
@export var tick_color := Color(1, 1, 1, 0.14)
@export var head_color := Color(0.224, 0.835, 1)

var level: LevelData:
	set(value):
		level = value
		queue_redraw()
## 正在放的小节（-1：没在演奏）。
var now_bar: int = -1:
	set(value):
		if value != now_bar:
			now_bar = value
			queue_redraw()
## 播放头在哪（像素，-1：不画）。
var head_x: float = -1.0:
	set(value):
		if not is_equal_approx(value, head_x):
			head_x = value
			queue_redraw()


func _draw() -> void:
	if level == null:
		return
	var font: Font = get_theme_font(&"font", &"FaintLabel")
	var font_size: int = get_theme_font_size(&"font_size", &"FaintLabel")
	var w: float = StudioGrid.BAR_W
	var base: float = size.y - 7.0
	for b: int in level.bars:
		var x: float = b * w
		var slot_tick: bool = b % ClipData.BARS == 0
		draw_line(Vector2(x, 2.0 if slot_tick else size.y - 9.0), Vector2(x, size.y), tick_color, 2.0 if slot_tick else 1.0)
		for k: int in range(1, StudioGrid.BEATS):
			var bx: float = x + k * w / StudioGrid.BEATS
			draw_line(Vector2(bx, size.y - 4.0), Vector2(bx, size.y), tick_color, 1.0)
		draw_string(font, Vector2(x + 6.0, base), str(b + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, now_color if b == now_bar else number_color)
	if head_x >= 0.0:
		draw_colored_polygon(PackedVector2Array([Vector2(head_x - 6.0, size.y - 10.0), Vector2(head_x + 6.0, size.y - 10.0), Vector2(head_x, size.y)]), head_color)
