extends PanelContainer
## 色彩 mockup 上面那一栏（原来的 Technic 一排）的一格：一种色彩。圆点 + 名字 + 一句感觉（没有就只有名字）。
## 整块（外框、光）染成这种色彩；鼠标停上去出 tooltip（贴在格子下面，样子用 Technic 的 tooltip）写这种色彩听起来怎样。
## 不分色彩时只有一格，写一句说明，没有 tooltip。节点在 color_swatch.tscn。

const TIP := preload("res://ui/neon/neon_technic_tip.tscn")
## 不分色彩那一格的颜色。
const NONE_COLOR := Color(0.62, 0.68, 0.9)

var title: String
var tint: Color


func show_swatch(swatch_name: String, mood: String, sound: String, color: Color) -> void:
	title = swatch_name
	tint = color
	(%Name as Label).text = swatch_name
	(%Mood as Label).text = mood
	(%Mood as CanvasItem).visible = mood != ""
	(%Dot as CanvasItem).visible = true
	(%Dot as CanvasItem).self_modulate = color
	self_modulate = color.lerp(Color.WHITE, 0.2)
	(%Name as CanvasItem).self_modulate = color.lerp(Color.WHITE, 0.45)
	tooltip_text = sound


## 不分色彩：只写一句，没有圆点、没有 tooltip。
func show_note(note_title: String, note: String) -> void:
	show_swatch(note_title, note, "", NONE_COLOR)
	(%Dot as CanvasItem).visible = false


func _make_custom_tooltip(for_text: String) -> Object:
	var tip: NeonTechnicTip = TIP.instantiate()
	tip.show_technic(title, for_text, "", tint, "色彩")
	return tip


## tooltip 贴在这一格旁边（先下面）。
func _tooltip_anchor() -> Rect2:
	return get_global_rect()
