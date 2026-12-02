extends HBoxContainer
## 色彩 mockup：Tracklist 一段下面的“色彩组合”（原来“段得分”的位置）。两块小牌，凑成了就亮：
## - 同色：这一段至少 3 张 Clip、全是同一种色彩（原来的“纯正”）。亮起来是那种色彩的颜色。
## - 四色齐：这一段四种色彩都有。亮起来是黄色。
## 哪几块显示看 Ctrl+D 的“段上的色彩组合”；不分色彩时整行空着（高度留着，下面不跳）。
## 亮 / 暗两种样子在 color_combo.tscn（lit_style / dim_style），这里只换。小牌上的字不变，亮暗换了旁边不动。

## 四色齐亮起来的颜色。
const ALL_COLOR := Color(1, 0.89, 0.23)
## 暗着的字。
const DIM_TEXT := Color(1, 1, 1, 0.42)

@export var lit_style: StyleBox
@export var dim_style: StyleBox


## on：分不分色彩；show_same / show_all：显示哪几块；same / all：凑成了没有；same_color：同色是哪种颜色。
func show_combo(on: bool, show_same: bool, show_all: bool, same: bool, same_color: Color, all: bool) -> void:
	(%Caption as CanvasItem).visible = on
	(%Same as CanvasItem).visible = on and show_same
	(%All as CanvasItem).visible = on and show_all
	_light(%Same, %SameText, same, same_color)
	_light(%All, %AllText, all, ALL_COLOR)


func same_lit() -> bool:
	return (%Same as CanvasItem).visible and (%Same as Control).get_theme_stylebox(&"panel") == lit_style


func all_lit() -> bool:
	return (%All as CanvasItem).visible and (%All as Control).get_theme_stylebox(&"panel") == lit_style


func _light(chip: Control, text: Label, lit: bool, color: Color) -> void:
	chip.add_theme_stylebox_override(&"panel", lit_style if lit else dim_style)
	chip.self_modulate = color if lit else Color.WHITE
	text.self_modulate = (NeonLook.INK_DARK if color.get_luminance() > 0.5 else Color.WHITE) if lit else DIM_TEXT
