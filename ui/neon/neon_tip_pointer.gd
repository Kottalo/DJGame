extends Control
## tooltip 指向牌的小箭头（霓虹 tooltip 用）：和框一样大，叠在框上面，箭头画在框外面那一边。
## 箭头的底边压住框的描边（看起来是从框里长出来的），两条斜边是这张牌颜色的线，外面一层淡光。
## 箭头多大、线多粗在主题的 TipPointer（constants：size、line_width；colors：fill）。

var tint: Color = Color.WHITE:
	set(value):
		tint = value
		queue_redraw()

var _side: int = 0
var _along: float = -1.0


## 箭头尖伸出框外多远（框的边到箭头尖）。
func reach() -> float:
	return get_theme_constant(&"size", &"TipPointer") - (get_theme_constant(&"line_width", &"TipPointer") + 1.0)


## side：tooltip 在牌的哪边（TipLayer.Side：0 下、1 上、2 右、3 左），箭头画在朝着牌的那条边；along：箭头尖在那条边上的位置。
func point(side: int, along: float) -> void:
	_side = side
	_along = along
	queue_redraw()


func _draw() -> void:
	if _along < 0.0:
		return
	var half: float = get_theme_constant(&"size", &"TipPointer")
	var width: float = get_theme_constant(&"line_width", &"TipPointer")
	var fill: Color = get_theme_color(&"fill", &"TipPointer") * Color(tint.r, tint.g, tint.b, 1.0)
	# 箭头离框的角远一点（框是圆角）。
	var corner: float = half + 18.0
	var edge_len: float = size.x if _side <= 1 else size.y
	var a: float = clampf(_along, corner, maxf(corner, edge_len - corner))
	var base_in: float = width + 1.0
	var pts: PackedVector2Array
	match _side:
		0:  # tooltip 在牌下面：箭头在上边，往上指
			pts = [Vector2(a - half, base_in), Vector2(a, -half + base_in), Vector2(a + half, base_in)]
		1:  # 在上面：箭头在下边，往下指
			pts = [Vector2(a - half, size.y - base_in), Vector2(a, size.y + half - base_in), Vector2(a + half, size.y - base_in)]
		2:  # 在右边：箭头在左边，往左指
			pts = [Vector2(base_in, a - half), Vector2(-half + base_in, a), Vector2(base_in, a + half)]
		_:  # 在左边：箭头在右边，往右指
			pts = [Vector2(size.x - base_in, a - half), Vector2(size.x + half - base_in, a), Vector2(size.x - base_in, a + half)]
	draw_colored_polygon(pts, fill)
	var edge := PackedVector2Array([pts[0], pts[1], pts[2]])
	draw_polyline(edge, Color(tint, 0.25), width + 5.0, true)
	draw_polyline(edge, Color(tint.lerp(Color.WHITE, 0.25), 1.0), width, true)
