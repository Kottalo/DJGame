@tool
class_name NeonStyleBox
extends StyleBox
## 霓虹 UI 的 StyleBox（脚本画的，和 StyleBoxFlat 一样放在主题里、在检查器里调）。StyleBoxFlat 做不到的几样都在这里：
## - 底色上下渐变（fill_top → fill_bottom）；
## - 描边上下渐变（border_top → border_bottom），上亮下暗就是玻璃的边；
## - 光：往外柔和地淡掉（指数衰减，不是 StyleBoxFlat 那种一条线性的色带），也可以往里透一点（inner_glow_size）；
## - 外面再套一圈细线（ring_*，比如 LIVE 按钮外面那圈青色的线）；
## - 角：圆角或切角（corner_style），四个角各自的半径；半径给得很大就是圆 / 胶囊。
## 都是带顶点颜色的三角形，边缘自己做抗锯齿（aa 像素的羽化）。同一个大小的网格只算一次（_cache）。
## 内容边距用 StyleBox 自带的 content_margin_*。

enum CornerStyle { ROUND, CHAMFER }

## 光分几圈画（圈之间线性过渡，圈越靠里越密）。
const GLOW_RINGS := 9

@export_group("形状")
@export var corner_style: CornerStyle = CornerStyle.ROUND:
	set(v):
		corner_style = v
		_touch()
@export_range(0, 400) var corner_radius_top_left: int = 0:
	set(v):
		corner_radius_top_left = v
		_touch()
@export_range(0, 400) var corner_radius_top_right: int = 0:
	set(v):
		corner_radius_top_right = v
		_touch()
@export_range(0, 400) var corner_radius_bottom_right: int = 0:
	set(v):
		corner_radius_bottom_right = v
		_touch()
@export_range(0, 400) var corner_radius_bottom_left: int = 0:
	set(v):
		corner_radius_bottom_left = v
		_touch()
## 圆角一个角分几段。
@export_range(2, 24) var corner_detail: int = 10:
	set(v):
		corner_detail = v
		_touch()
## 边缘羽化多宽（像素）。
@export_range(0.0, 3.0) var aa: float = 1.0:
	set(v):
		aa = v
		_touch()

@export_group("底色")
@export var draw_fill: bool = true:
	set(v):
		draw_fill = v
		_touch()
@export var fill_top: Color = Color(0.1, 0.12, 0.25):
	set(v):
		fill_top = v
		_touch()
@export var fill_bottom: Color = Color(0.05, 0.06, 0.15):
	set(v):
		fill_bottom = v
		_touch()

@export_group("描边")
@export_range(0.0, 12.0) var border_width: float = 0.0:
	set(v):
		border_width = v
		_touch()
@export var border_top: Color = Color(1, 1, 1, 0.6):
	set(v):
		border_top = v
		_touch()
@export var border_bottom: Color = Color(1, 1, 1, 0.2):
	set(v):
		border_bottom = v
		_touch()

@export_group("光")
## 往外多远淡完（0 不发光）。
@export_range(0.0, 120.0) var glow_size: float = 0.0:
	set(v):
		glow_size = v
		_touch()
@export var glow_color: Color = Color(1, 1, 1, 0.5):
	set(v):
		glow_color = v
		_touch()
## 光的强弱（乘在 glow_color 的透明度上；画面的“发光”旋钮动的就是它）。
@export_range(0.0, 3.0) var glow_strength: float = 1.0:
	set(v):
		glow_strength = v
		_touch()
## 淡得多快：越大越贴着边（1 接近线性，6 很贴边）。
@export_range(0.5, 10.0) var glow_falloff: float = 4.0:
	set(v):
		glow_falloff = v
		_touch()
## 往里透多远（0 不往里）。画在底色上面、描边下面。
@export_range(0.0, 120.0) var inner_glow_size: float = 0.0:
	set(v):
		inner_glow_size = v
		_touch()
@export_range(0.0, 3.0) var inner_glow_strength: float = 0.5:
	set(v):
		inner_glow_strength = v
		_touch()

@export_group("外圈细线")
## 离边多远。
@export_range(0.0, 40.0) var ring_gap: float = 4.0:
	set(v):
		ring_gap = v
		_touch()
## 多粗（0 不画）。
@export_range(0.0, 8.0) var ring_width: float = 0.0:
	set(v):
		ring_width = v
		_touch()
@export var ring_color: Color = Color(0.16, 0.85, 1, 0.8):
	set(v):
		ring_color = v
		_touch()

## 大小 → [点, 颜色, 序号]。
var _cache: Dictionary = {}


func _init() -> void:
	set_content_margin_all(0.0)


func _touch() -> void:
	_cache.clear()
	emit_changed()


func _get_draw_rect(rect: Rect2) -> Rect2:
	return rect.grow(maxf(glow_size, ring_gap + ring_width + aa) if (glow_size > 0.0 or ring_width > 0.0) else aa)


func _draw(to_canvas_item: RID, rect: Rect2) -> void:
	if rect.size.x < 1.0 or rect.size.y < 1.0:
		return
	if not _cache.has(rect):
		if _cache.size() > 24:
			_cache.clear()
		_cache[rect] = _build(rect)
	var mesh: Array = _cache[rect]
	if (mesh[2] as PackedInt32Array).is_empty():
		return
	RenderingServer.canvas_item_add_triangle_array(to_canvas_item, mesh[2], mesh[0], mesh[1])


# ---------- 网格 ----------

func _build(rect: Rect2) -> Array:
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var limit: float = minf(rect.size.x, rect.size.y) * 0.5
	var radii: Array[float] = [
		minf(corner_radius_top_left, limit), minf(corner_radius_top_right, limit),
		minf(corner_radius_bottom_right, limit), minf(corner_radius_bottom_left, limit)]
	var half_aa: float = aa * 0.5
	var edge_out: PackedVector2Array = _outline(rect, radii, half_aa)
	var edge_in: PackedVector2Array = _outline(rect, radii, -half_aa)

	# 1. 往外的光（最先画，在最下面）
	var glow_a: float = glow_color.a * glow_strength
	if glow_size > 0.0 and glow_a > 0.001:
		_glow(pts, cols, idx, rect, radii, glow_size, glow_a, 1.0)

	# 2. 底色：中间一个扇面（颜色按 y 线性变，怎么分三角形都对），外面一圈羽化
	if draw_fill and (fill_top.a > 0.001 or fill_bottom.a > 0.001):
		var base: int = pts.size()
		pts.append(rect.get_center())
		cols.append(fill_top.lerp(fill_bottom, 0.5))
		for p: Vector2 in edge_in:
			pts.append(p)
			cols.append(_grad(fill_top, fill_bottom, p, rect))
		var n: int = edge_in.size()
		for i: int in n:
			idx.append(base)
			idx.append(base + 1 + i)
			idx.append(base + 1 + (i + 1) % n)
		_band(pts, cols, idx, edge_in, _colors(edge_in, fill_top, fill_bottom, rect, 1.0),
			edge_out, _colors(edge_out, fill_top, fill_bottom, rect, 0.0))

	# 3. 往里透的光（在底色上面）
	var inner_a: float = glow_color.a * glow_strength * inner_glow_strength
	if inner_glow_size > 0.0 and inner_a > 0.001:
		_glow(pts, cols, idx, rect, radii, minf(inner_glow_size, limit), inner_a, -1.0)

	# 4. 描边：外缘羽化、实的一段、内缘羽化
	if border_width > 0.0 and (border_top.a > 0.001 or border_bottom.a > 0.001):
		var w: float = minf(border_width, limit)
		_band(pts, cols, idx, edge_out, _colors(edge_out, border_top, border_bottom, rect, 0.0),
			edge_in, _colors(edge_in, border_top, border_bottom, rect, 1.0))
		var inner_solid: PackedVector2Array = edge_in
		if w > aa:
			inner_solid = _outline(rect, radii, -(w - half_aa))
			_band(pts, cols, idx, edge_in, _colors(edge_in, border_top, border_bottom, rect, 1.0),
				inner_solid, _colors(inner_solid, border_top, border_bottom, rect, 1.0))
		var inner_end: PackedVector2Array = _outline(rect, radii, -(maxf(w, aa) + half_aa))
		_band(pts, cols, idx, inner_solid, _colors(inner_solid, border_top, border_bottom, rect, 1.0),
			inner_end, _colors(inner_end, border_top, border_bottom, rect, 0.0))

	# 5. 外面再套一圈细线
	if ring_width > 0.0 and ring_color.a > 0.001:
		var clear: Color = Color(ring_color, 0.0)
		var a: PackedVector2Array = _outline(rect, radii, ring_gap - half_aa)
		var b: PackedVector2Array = _outline(rect, radii, ring_gap + half_aa)
		var c: PackedVector2Array = _outline(rect, radii, ring_gap + maxf(ring_width, aa) - half_aa)
		var d: PackedVector2Array = _outline(rect, radii, ring_gap + maxf(ring_width, aa) + half_aa)
		_band(pts, cols, idx, a, _flat(a.size(), clear), b, _flat(b.size(), ring_color))
		_band(pts, cols, idx, b, _flat(b.size(), ring_color), c, _flat(c.size(), ring_color))
		_band(pts, cols, idx, c, _flat(c.size(), ring_color), d, _flat(d.size(), clear))
	return [pts, cols, idx]


## 从边往外（dir = 1）或往里（dir = -1）的光：GLOW_RINGS 圈，透明度按指数衰减。
func _glow(pts: PackedVector2Array, cols: PackedColorArray, idx: PackedInt32Array, rect: Rect2, radii: Array[float],
		reach: float, alpha: float, dir: float) -> void:
	var prev: PackedVector2Array = _outline(rect, radii, 0.0)
	var prev_a: float = alpha
	var k: float = glow_falloff
	var floor_a: float = exp(-k)
	for j: int in range(1, GLOW_RINGS + 1):
		var t: float = pow(float(j) / GLOW_RINGS, 1.6)
		var a: float = alpha * (exp(-k * t) - floor_a) / (1.0 - floor_a)
		var next: PackedVector2Array = _outline(rect, radii, dir * reach * t)
		_band(pts, cols, idx, prev, _flat(prev.size(), Color(glow_color, prev_a)), next, _flat(next.size(), Color(glow_color, a)))
		prev = next
		prev_a = a


## 两圈点（点数一样）之间连成一条带子。
func _band(pts: PackedVector2Array, cols: PackedColorArray, idx: PackedInt32Array,
		a: PackedVector2Array, a_cols: PackedColorArray, b: PackedVector2Array, b_cols: PackedColorArray) -> void:
	var base: int = pts.size()
	var n: int = a.size()
	pts.append_array(a)
	cols.append_array(a_cols)
	pts.append_array(b)
	cols.append_array(b_cols)
	for i: int in n:
		var j: int = (i + 1) % n
		idx.append(base + i)
		idx.append(base + j)
		idx.append(base + n + j)
		idx.append(base + i)
		idx.append(base + n + j)
		idx.append(base + n + i)


func _flat(n: int, color: Color) -> PackedColorArray:
	var out := PackedColorArray()
	out.resize(n)
	out.fill(color)
	return out


## 一圈点各自的颜色：按 y 从 top 到 bottom，透明度再乘 alpha。
func _colors(points: PackedVector2Array, top: Color, bottom: Color, rect: Rect2, alpha: float) -> PackedColorArray:
	var out := PackedColorArray()
	out.resize(points.size())
	for i: int in points.size():
		var c: Color = _grad(top, bottom, points[i], rect)
		c.a *= alpha
		out[i] = c
	return out


func _grad(top: Color, bottom: Color, p: Vector2, rect: Rect2) -> Color:
	return top.lerp(bottom, clampf((p.y - rect.position.y) / rect.size.y, 0.0, 1.0))


## 离边 d 像素（正的往外，负的往里）的一圈点，顺时针，从左上角起。
## 每个角固定出 2 × half 个点（不管圆角、切角、往外往里），所以不同的 d 点数一样，能一圈一圈连起来。
func _outline(rect: Rect2, radii: Array[float], d: float) -> PackedVector2Array:
	var half: int = maxi(2, corner_detail / 2 + 1)
	var out := PackedVector2Array()
	var p: Vector2 = rect.position
	var e: Vector2 = rect.end
	# 角的位置、沿着来的那条边往回的方向、沿着去的那条边的方向（顺时针：左上、右上、右下、左下）
	var corners: Array[Vector2] = [p, Vector2(e.x, p.y), e, Vector2(p.x, e.y)]
	var back: Array[Vector2] = [Vector2(0, 1), Vector2(-1, 0), Vector2(0, -1), Vector2(1, 0)]
	var forth: Array[Vector2] = [Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0), Vector2(0, -1)]
	for i: int in 4:
		var r: float = radii[i]
		var c: Vector2 = corners[i]
		var from: float = PI + i * PI * 0.5
		if corner_style == CornerStyle.ROUND:
			var radius: float = r + d
			if radius <= 0.0:
				# 往里缩过了圆角：缩成一个尖角
				var sharp: Vector2 = c + (back[i] + forth[i]) * -d
				for j: int in half * 2:
					out.append(sharp)
			else:
				var center: Vector2 = c + (back[i] + forth[i]) * r
				for j: int in half * 2:
					out.append(center + Vector2.from_angle(from + PI * 0.5 * j / (half * 2 - 1)) * radius)
		else:
			var first: Vector2 = c + back[i] * r
			var second: Vector2 = c + forth[i] * r
			if d >= 0.0:
				# 往外：两个顶点各绕 45°
				for j: int in half:
					out.append(first + Vector2.from_angle(from + PI * 0.25 * j / (half - 1)) * d)
				for j: int in half:
					out.append(second + Vector2.from_angle(from + PI * 0.25 + PI * 0.25 * j / (half - 1)) * d)
			else:
				# 往里：三条边平行内移，求交点；切角太小就缩成一个尖角
				var inset: float = -d
				var along: float = r + inset * (sqrt(2.0) - 1.0)
				if along < inset:
					along = inset
				var first_in: Vector2 = c + forth[i] * inset + back[i] * along
				var second_in: Vector2 = c + forth[i] * along + back[i] * inset
				for j: int in half:
					out.append(first_in)
				for j: int in half:
					out.append(second_in)
	return out
