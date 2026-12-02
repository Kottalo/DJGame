class_name NeonTechnic
extends Control
## 一张 Technic（可以买的、改结算规则的牌），做成一张黑胶唱片（用户 2026-12-02 定的样子：docs/ui/concept_neon_04_technic_vinyl.png）。
## 节点在 neon_technic.tscn：
## - Disc：左边的唱片，shader 画的（neon_vinyl.gdshader：纹路、反光、彩色圆标、外面一圈光），圆标里放图标（Mark）。
## - Pill：唱片压在它的左边的长条（主题的 Technic，NeonStyleBox，固定圆角），上面只写名字（用户定的）。
## - 效果写在 tooltip 里（neon_technic_tip）：固定贴在牌下面，放不下换方向（ui/tip_layer.gd 的 _tooltip_anchor）。
## - 鼠标停上去：长条亮一点，唱片外面的光亮起来。
## 每张牌一个颜色：唱片的圆标和光、长条（self_modulate 染整块）、名字、tooltip 都用它；圆标上的图标用深色。
## 有图（set_art：卡牌那种图片，潮流漫画风、粗轮廓线）的牌是画片唱片：图铺满整张唱片，中间一个小孔，没有圆标；
## 没图的先在圆标里放名字的头一个字。霓虹 mockup 里先拿现有的规则当示例。

## 圆标上的图标 / 字用这张牌的颜色压暗多少（圆标是亮的，图标用深色才看得清）。
const MARK_DARKEN := 0.78
const TIP := preload("res://ui/neon/neon_technic_tip.tscn")
const HOVER_TIME := 0.14
## 悬停时长条亮多少（乘在颜色上）、唱片外面的光多亮（平时是材质里的值）。
const HOVER_BRIGHT := 1.18
const HOVER_GLOW := 1.0

var tint: Color = Color.WHITE
var title: String = ""
var points: String = ""

var _glow_idle: float = 0.0
var _hover: Tween
var _flashes: int = 0


func _ready() -> void:
	_glow_idle = vinyl().get_shader_parameter(&"glow")
	mouse_entered.connect(_set_hover.bind(true))
	mouse_exited.connect(_set_hover.bind(false))


## text：效果的说明（放进 tooltip）；points：分数（“+20”，tooltip 右下角那颗）。
func show_technic(name_text: String, text: String, points_text: String, color: Color) -> void:
	tint = color
	title = name_text
	points = points_text
	tooltip_text = text
	(%Pill as CanvasItem).self_modulate = color
	vinyl().set_shader_parameter(&"accent", color)
	(%Letter as Label).text = name_text.left(1)
	(%Letter as CanvasItem).self_modulate = color.darkened(MARK_DARKEN)
	(%Glyph as CanvasItem).self_modulate = color.darkened(MARK_DARKEN)
	(%TechnicName as Label).text = name_text
	(%TechnicName as CanvasItem).self_modulate = color.lerp(Color.WHITE, 0.3)


## 图标：白色、透明底的贴图（只用形状）。给 null 就回到显示字。
func set_icon(texture: Texture2D) -> void:
	(%Glyph as TextureRect).texture = texture
	(%Glyph as CanvasItem).visible = texture != null
	(%Letter as CanvasItem).visible = texture == null


## 唱片上的图（卡牌那种图片，铺满整张、主体在正中间）：给了就铺满整张唱片（画片唱片）、不显示字；给 null 回到纯色圆标 + 字。
func set_art(texture: Texture2D) -> void:
	vinyl().set_shader_parameter(&"label_art", texture)
	vinyl().set_shader_parameter(&"has_art", 1.0 if texture else 0.0)
	(%Letter as CanvasItem).visible = texture == null and not (%Glyph as CanvasItem).visible


func has_art() -> bool:
	return vinyl().get_shader_parameter(&"has_art") > 0.5


## 这张唱片的材质（每张牌一份：local_to_scene）。
func vinyl() -> ShaderMaterial:
	return (%Vinyl as CanvasItem).material as ShaderMaterial


func hovered() -> bool:
	return (%Pill as CanvasItem).modulate.r > 1.01


## 这张牌在结算里起作用了：长条一下亮起来、唱片的光冲高、整张弹一下，再慢慢回去。strength 0–1。
func flash(strength: float = 1.0) -> void:
	if _hover:
		_hover.kill()
	var hot: float = 1.0 + 0.6 * strength
	var pill: CanvasItem = %Pill
	pill.modulate = Color(hot, hot, hot)
	vinyl().set_shader_parameter(&"glow", 1.0 + 0.8 * strength)
	pivot_offset = Vector2(size.y * 0.5, size.y * 0.5)
	scale = Vector2.ONE * (1.0 + 0.08 * strength)
	_flashes += 1
	var back: float = HOVER_BRIGHT if is_hovered() else 1.0
	_hover = create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_hover.tween_property(pill, "modulate", Color(back, back, back), 0.45)
	_hover.tween_method(func(v: float) -> void: vinyl().set_shader_parameter(&"glow", v),
		1.0 + 0.8 * strength, HOVER_GLOW if is_hovered() else _glow_idle, 0.6)
	_hover.tween_property(self, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK)


## 起作用过几次（自测看这个）。
func flashes() -> int:
	return _flashes


func is_hovered() -> bool:
	return get_global_rect().has_point(get_global_mouse_position()) and is_visible_in_tree()


func _make_custom_tooltip(for_text: String) -> Object:
	var tip: NeonTechnicTip = TIP.instantiate()
	tip.show_technic(title, for_text, points, tint)
	return tip


## tooltip 贴在整张牌（唱片和长条）旁边。
func _tooltip_anchor() -> Rect2:
	return get_global_rect()


## 先放下面（Technic 在画面上面那一排）。
func _tooltip_side() -> int:
	return 0


func _set_hover(on: bool) -> void:
	if _hover:
		_hover.kill()
	_hover = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var bright: float = HOVER_BRIGHT if on else 1.0
	_hover.tween_property(%Pill, "modulate", Color(bright, bright, bright), HOVER_TIME)
	_hover.tween_method(func(v: float) -> void: vinyl().set_shader_parameter(&"glow", v),
		vinyl().get_shader_parameter(&"glow"), HOVER_GLOW if on else _glow_idle, HOVER_TIME)
