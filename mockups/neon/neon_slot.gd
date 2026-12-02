class_name NeonSlot
extends Control
## 空格子 / 空的 Technic 位：一圈虚线框，中间一个加号。
## 线的颜色、粗细、虚线多长、加号多大在主题的 NeonSlot 这一类（colors / constants）。
## 角：Tracklist 的空格固定是圆角（和 Clip 卡片一样，半径是主题的 corner）；
## Technic 的空位（follows_panel）跟着面板的角（NeonLook.corner，半径是主题的 panel_corner）。
## Technic 的空位（record）照唱片的样子：虚线长条和 Technic 的长条一样高（上下缩进主题的 record_inset）、
## 一样是固定圆角（半径是主题的 record_corner），正中间一个虚线圆（放唱片的位置），加号在圆里。

## 跟着面板的角（Technic 的空位）。不勾就是固定圆角（Tracklist 的空格）。
@export var follows_panel: bool = false
## 唱片样子的空位（Technic）：长条上下缩进，中间加一个虚线圆。
@export var record: bool = false
## 唱片空位的圆有多大（长条高度的几分之几，是直径）。
const RECORD_CIRCLE := 0.8

var corner: NeonLook.PanelCorner = NeonLook.PanelCorner.ROUND


func _ready() -> void:
	add_to_group(&"neon_slot")
	resized.connect(queue_redraw)


## 面板的角变了（只有跟着面板的才变）。
func set_corner(value: NeonLook.PanelCorner) -> void:
	if follows_panel:
		corner = value
		queue_redraw()


func _draw() -> void:
	var width: float = get_theme_constant(&"line_width", &"NeonSlot")
	var radius: float = get_theme_constant(&"record_corner" if record else &"panel_corner" if follows_panel else &"corner", &"NeonSlot")
	var inset: float = get_theme_constant(&"record_inset", &"NeonSlot") if record else 0.0
	var rect := Rect2(Vector2(width * 0.5, width * 0.5 + inset), size - Vector2(width, width + inset * 2.0))
	var points: PackedVector2Array = outline(rect, radius, corner)
	var line: Color = get_theme_color(&"line", &"NeonSlot")
	var dash: float = get_theme_constant(&"dash", &"NeonSlot")
	var gap: float = get_theme_constant(&"gap", &"NeonSlot")
	draw_colored_polygon(points, get_theme_color(&"fill", &"NeonSlot"))
	_dashes(points, line, width, dash, gap)
	if record:
		_dashes(circle(size * 0.5, rect.size.y * RECORD_CIRCLE * 0.5), line, width, dash, gap)
	var plus_color: Color = get_theme_color(&"plus", &"NeonSlot")
	var half: float = get_theme_constant(&"plus_size", &"NeonSlot") * 0.5
	var plus_w: float = get_theme_constant(&"plus_width", &"NeonSlot")
	var c: Vector2 = size * 0.5
	draw_line(c - Vector2(half, 0), c + Vector2(half, 0), plus_color, plus_w, true)
	draw_line(c - Vector2(0, half), c + Vector2(0, half), plus_color, plus_w, true)


## 一圈边的点（顺时针、首尾不重复）：切角 8 个点，圆角每个角一段弧，直角 4 个点。
static func outline(rect: Rect2, radius: float, kind: NeonLook.PanelCorner) -> PackedVector2Array:
	var p: Vector2 = rect.position
	var e: Vector2 = rect.end
	var r: float = minf(radius, minf(rect.size.x, rect.size.y) * 0.5)
	var pts := PackedVector2Array()
	match kind:
		NeonLook.PanelCorner.SQUARE:
			pts = PackedVector2Array([p, Vector2(e.x, p.y), e, Vector2(p.x, e.y)])
		NeonLook.PanelCorner.CHAMFER:
			pts = PackedVector2Array([
				Vector2(p.x + r, p.y), Vector2(e.x - r, p.y), Vector2(e.x, p.y + r), Vector2(e.x, e.y - r),
				Vector2(e.x - r, e.y), Vector2(p.x + r, e.y), Vector2(p.x, e.y - r), Vector2(p.x, p.y + r)])
		NeonLook.PanelCorner.ROUND:
			var centers: Array[Vector2] = [Vector2(e.x - r, p.y + r), Vector2(e.x - r, e.y - r), Vector2(p.x + r, e.y - r), Vector2(p.x + r, p.y + r)]
			for i: int in 4:
				var start: float = -PI * 0.5 + i * PI * 0.5
				for k: int in 9:
					pts.append(centers[i] + Vector2.from_angle(start + PI * 0.5 * k / 8.0) * r)
	return pts


## 一个圆的点（顺时针、首尾不重复）。
static func circle(center: Vector2, radius: float, segments: int = 64) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i: int in segments:
		pts.append(center + Vector2.from_angle(TAU * i / segments) * radius)
	return pts


## 沿着一圈点画虚线（过角的时候接着量，不从头算）。
func _dashes(points: PackedVector2Array, color: Color, width: float, dash: float, gap: float) -> void:
	var on: bool = true
	var left: float = dash
	for i: int in points.size():
		var a: Vector2 = points[i]
		var b: Vector2 = points[(i + 1) % points.size()]
		var length: float = a.distance_to(b)
		if length < 0.001:
			continue
		var dir: Vector2 = (b - a) / length
		var t: float = 0.0
		while t < length:
			var step: float = minf(left, length - t)
			if on:
				draw_line(a + dir * t, a + dir * (t + step), color, width, true)
			t += step
			left -= step
			if left <= 0.001:
				on = not on
				left = dash if on else gap
