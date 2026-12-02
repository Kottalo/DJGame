extends Control
## 分数条里的细刻度（霓虹 mockup）：等距画 count - 1 条短竖线。颜色、长短、粗细在主题的 NeonTicks 这一类。

@export var count: int = 20


func _ready() -> void:
	resized.connect(queue_redraw)


func _draw() -> void:
	var color: Color = get_theme_color(&"tick", &"NeonTicks")
	var length: float = get_theme_constant(&"tick_length", &"NeonTicks")
	var width: float = get_theme_constant(&"tick_width", &"NeonTicks")
	var y0: float = (size.y - length) * 0.5
	for i: int in range(1, count):
		var x: float = roundf(size.x * i / count)
		draw_line(Vector2(x, y0), Vector2(x, y0 + length), color, width)
