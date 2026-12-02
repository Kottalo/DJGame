extends NeonTile
## 色彩 mockup 的 Clip 卡片：霓虹的卡片（ui/neon/neon_tile.tscn）继承下来，多了几样显示色彩的节点（color_tile.tscn）。
## 原来写风格的那一行一直藏着。卡片上怎么显示色彩（Ctrl+D 的“卡片上怎么显示”，一次只开一样）：
## - LINE：名字下面那一行换成色点 + 色彩名；
## - BAR：卡片左边一道竖的色条；
## - BADGE：右上角一块写色彩名的小牌（跟着字的长短，靠右）；
## - GLOW：卡片外面一圈色彩颜色的霓虹细线和光（%Ring；卡片还是音部色，原来的光也换成色彩的颜色）；
## - FILL：整张卡片换成色彩的颜色（音部靠图标和音部标签认）。
## 点一下换成下一种色彩（只换这一张，试段上的组合用），发 recolored。

enum Show { LINE, BAR, BADGE, GLOW, FILL }

signal recolored

## 这一套里的第几种色彩。
var swatch: int = 0
var color_set: MockColorSet
var show_mode: Show = Show.LINE
var _look: NeonLook


func _ready() -> void:
	super()
	(%Genre as CanvasItem).visible = false


func set_color(colors: MockColorSet, index: int, mode: Show, look: NeonLook) -> void:
	color_set = colors
	swatch = index
	show_mode = mode
	apply_look(look)


func has_color() -> bool:
	return color_set != null and color_set.has_colors()


func swatch_color() -> Color:
	return color_set.colors[swatch % color_set.count()] if has_color() else Color.WHITE


func swatch_name() -> String:
	return color_set.names[swatch % color_set.count()] if has_color() else ""


func tint_color() -> Color:
	if show_mode == Show.FILL and has_color():
		return swatch_color()
	return super()


func apply_look(look: NeonLook) -> void:
	_look = look
	super(look)
	var on: bool = has_color()
	(%Genre as CanvasItem).visible = false
	(%ColorRow as CanvasItem).visible = on and show_mode == Show.LINE
	(%Bar as CanvasItem).visible = on and show_mode == Show.BAR
	(%BadgeRow as CanvasItem).visible = on and show_mode == Show.BADGE
	(%Ring as CanvasItem).visible = on and show_mode == Show.GLOW
	if not on:
		return
	var c: Color = swatch_color()
	(%Ring as CanvasItem).self_modulate = c
	(%Dot as CanvasItem).self_modulate = c
	var line: Label = %ColorName
	line.text = swatch_name()
	line.self_modulate = Color(paint.ink, 0.85)
	line.add_theme_color_override(&"font_shadow_color", TEXT_SHADOW if paint.text_shadow else Color(0, 0, 0, 0))
	(%Bar as CanvasItem).self_modulate = c
	(%Badge as CanvasItem).self_modulate = c
	(%BadgeText as Label).text = swatch_name()
	(%BadgeText as CanvasItem).self_modulate = NeonLook.INK_DARK if c.get_luminance() > 0.5 else Color.WHITE
	if show_mode == Show.GLOW:
		var base: NeonStyleBox = get_theme_stylebox(&"panel", &"TileGlow") as NeonStyleBox
		_glow.add_theme_stylebox_override(&"panel", look.glow_box(base, look.paint(c)))


func _gui_input(event: InputEvent) -> void:
	var press: InputEventMouseButton = event as InputEventMouseButton
	if press == null or not press.pressed or press.button_index != MOUSE_BUTTON_LEFT or not has_color():
		return
	swatch = (swatch + 1) % color_set.count()
	apply_look(_look)
	flash(0.8, swatch_color())
	recolored.emit()
	accept_event()
