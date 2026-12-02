class_name NeonTile
extends Control
## 霓虹 mockup 的一张 Clip（Tracklist 的一格、下面 Clip 栏的一张都用它）。节点在 neon_tile.tscn：
## Body（悬停时抬起来的那一层）里有 Glow（外面一圈光）、Shape（卡片：圆角、渐变底色、描边）、内容（图标、音部、名字、风格、分）。
## - 形状、描边多粗、光多大在主题的 TileShape / TileGlow（NeonStyleBox）；颜色按音部算（NeonLook.paint），
##   每种音部一份上好色的 StyleBox（NeonLook 记着，同音部的卡片共用）。
## - 平时光淡一些，鼠标停上去卡片抬起来、亮一点、光亮起来。
## - 图标：音部数据里的图标（PartData.icon）；set_icon() 可以换成别的（挑图标的预览用）。
##   白色、透明底的贴图，颜色跟着卡片的字；没有就显示音部的头一个字母（占位）。

const HOVER_LIFT := 6.0
const HOVER_TIME := 0.14
## 悬停时卡片亮一点（乘在颜色上）。
const HOVER_BRIGHT := 1.12
## 平时光的透明度（悬停时是 1）。
const GLOW_IDLE := 0.55
const TEXT_SHADOW := Color(0, 0, 0, 0.3)
## 游戏里用的样子（霓虹 mockup 会传它自己调过的）。
const DEFAULT_LOOK := preload("res://ui/neon/neon_look.tres")

var clip: ClipData
## 现在用的颜色（自测查颜色用）。
var paint: NeonLook.Paint

var _hover_tween: Tween
var _flash_tween: Tween

@onready var _body: Control = %Body
@onready var _glow: Panel = %Glow
@onready var _shape: Panel = %Shape


func _ready() -> void:
	add_to_group(&"neon_tile")
	_glow.modulate.a = GLOW_IDLE
	mouse_entered.connect(_set_hover.bind(true))
	mouse_exited.connect(_set_hover.bind(false))


func show_clip(c: ClipData, look: NeonLook = null) -> void:
	if look == null:
		look = DEFAULT_LOOK
	clip = c
	var part: PartData = Catalog.part(c.part)
	var genre: GenreData = Catalog.genre(c.genre)
	(%Part as Label).text = part.tag() if part else str(c.part).to_upper()
	(%Letter as Label).text = (%Part as Label).text.left(1)
	(%Name as Label).text = c.title
	(%Genre as Label).text = genre.title if genre else str(c.genre)
	(%Value as Label).text = "+%d" % c.value
	set_icon(part.icon if part else null)
	apply_look(look)


func apply_look(look: NeonLook) -> void:
	var part: PartData = Catalog.part(clip.part) if clip else null
	paint = look.paint(part.color if part else Color.WHITE)
	_shape.add_theme_stylebox_override(&"panel", look.shape_box(get_theme_stylebox(&"panel", &"TileShape") as NeonStyleBox, paint))
	_glow.add_theme_stylebox_override(&"panel", look.glow_box(get_theme_stylebox(&"panel", &"TileGlow") as NeonStyleBox, paint))
	(%Part as Label).self_modulate = Color(paint.accent, 0.82)
	(%Name as Label).self_modulate = paint.ink
	(%Genre as Label).self_modulate = Color(paint.ink, 0.85)
	(%Icon as Control).self_modulate = paint.chip
	(%Letter as Label).self_modulate = paint.letter
	(%Glyph as CanvasItem).self_modulate = paint.letter
	var shadow: Color = TEXT_SHADOW if paint.text_shadow else Color(0, 0, 0, 0)
	for label: Label in [%Part, %Name, %Genre] as Array[Label]:
		label.add_theme_color_override(&"font_shadow_color", shadow)


## 图标：白色、透明底的贴图（只用它的形状，颜色跟着卡片的字）。给 null 就回到显示字母。
func set_icon(texture: Texture2D) -> void:
	(%Glyph as TextureRect).texture = texture
	(%Glyph as Control).visible = texture != null
	(%Letter as Control).visible = texture == null


func has_icon() -> bool:
	return (%Glyph as Control).visible


func shape_box() -> NeonStyleBox:
	return _shape.get_theme_stylebox(&"panel") as NeonStyleBox


func glow_box() -> NeonStyleBox:
	return _glow.get_theme_stylebox(&"panel") as NeonStyleBox


func hovered() -> bool:
	return _body.position.y < -0.5


## 卡片的那一层（悬停抬起、跟着拍子跳的是它）。
func body() -> Control:
	return _body


## 外面的光亮一下再暗回去（strength 0–1），卡片跟着鼓一下（跟拍子、算到分的时候）。
## color 不给就用这张卡片自己的颜色。
func flash(strength: float, color: Color = Color(0, 0, 0, 0), time: float = 0.32) -> void:
	if _flash_tween:
		_flash_tween.kill()
	_glow.self_modulate = Color.WHITE if color.a == 0.0 else color
	_glow.modulate.a = maxf(_glow.modulate.a, minf(1.0, GLOW_IDLE + strength))
	_body.pivot_offset = _body.size * 0.5
	_body.scale = Vector2.ONE * (1.0 + 0.045 * strength)
	_flash_tween = create_tween().set_parallel()
	_flash_tween.tween_property(_glow, "modulate:a", 1.0 if hovered() else GLOW_IDLE, time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_flash_tween.tween_property(_body, "scale", Vector2.ONE, time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_flash_tween.chain().tween_property(_glow, "self_modulate", Color.WHITE, 0.2)


func _set_hover(on: bool) -> void:
	if _hover_tween:
		_hover_tween.kill()
	_hover_tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_hover_tween.tween_property(_body, "position:y", -HOVER_LIFT if on else 0.0, HOVER_TIME)
	_hover_tween.tween_property(_glow, "modulate:a", 1.0 if on else GLOW_IDLE, HOVER_TIME)
	var bright: float = HOVER_BRIGHT if on else 1.0
	_hover_tween.tween_property(_shape, "self_modulate", Color(bright, bright, bright), HOVER_TIME)
