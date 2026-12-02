class_name NeonTile
extends Control
## 霓虹 mockup 的一张 Clip（Tracklist 的一格、下面 Clip 栏的一张都用它）。节点在 neon_tile.tscn：
## Body（跟着拍子鼓一下的那一层）里有 Glow（外面一圈光）、Shape（卡片：圆角、渐变底色、描边）、Sheen（悬停扫过去的光）、
## 内容（图标、音部、名字、风格、分）。
## - 形状、描边多粗、光多大在主题的 TileShape / TileGlow（NeonStyleBox）；颜色按音部算（NeonLook.paint），
##   每种音部一份上好色的 StyleBox（NeonLook 记着，同音部的卡片共用）。
## - 平时光淡一些。鼠标停上去：卡片不动（不抬起来：抬起来会被滚动框裁掉，用户也嫌没创意），
##   一道斜光从左扫到右，卡片亮一点，然后跟着游戏的拍子（LevelData.BPM）“活过来”：每一拍光闪一下、图标像音箱的纸盆一样弹一下，移开就停。
## - 图标：音部数据里的图标（PartData.icon）；set_icon() 可以换成别的（挑图标的预览用）。
##   白色、透明底的贴图，颜色跟着卡片的字；没有就显示音部的头一个字母（占位）。

const HOVER_TIME := 0.14
## 悬停时卡片亮一点（乘在颜色上）；每一拍先亮到 BEAT_BRIGHT 再回来。
const HOVER_BRIGHT := 1.1
const BEAT_BRIGHT := 1.22
## 平时光的透明度（悬停时在 BEAT_GLOW_LOW 和 1 之间跟着拍子闪）。
const GLOW_IDLE := 0.55
const BEAT_GLOW_LOW := 0.72
## 悬停时的拍子（和音乐一样，LevelData.BPM）；每一拍图标弹多大、多久回来。
const BEAT_SEC := 60.0 / LevelData.BPM
const BEAT_KICK := 1.14
const BEAT_DECAY := 0.34
## 扫光：从左边外面扫到右边外面要多久。
const SWEEP_TIME := 0.5
const TEXT_SHADOW := Color(0, 0, 0, 0.3)
## 游戏里用的样子（霓虹 mockup 会传它自己调过的）。
const DEFAULT_LOOK := preload("res://ui/neon/neon_look.tres")

var clip: ClipData
## 现在用的颜色（自测查颜色用）。
var paint: NeonLook.Paint

var _hover_tween: Tween
var _flash_tween: Tween
var _sweep_tween: Tween
var _beat_tween: Tween
var _hovered: bool = false
var _beat_left: float = 0.0
## 悬停以来弹了几拍（自测用）。
var _beats: int = 0

@onready var _body: Control = %Body
@onready var _glow: Panel = %Glow
@onready var _shape: Panel = %Shape
@onready var _sheen: ColorRect = %Sheen
@onready var _icon: Control = %Icon


func _ready() -> void:
	add_to_group(&"neon_tile")
	_glow.modulate.a = GLOW_IDLE
	mouse_entered.connect(_set_hover.bind(true))
	mouse_exited.connect(_set_hover.bind(false))
	_sheen.resized.connect(_fit_sheen)
	_fit_sheen()
	set_process(false)


func _process(delta: float) -> void:
	_beat_left -= delta
	if _beat_left <= 0.0:
		_beat_left += BEAT_SEC
		_beat()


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
	paint = look.paint(tint_color())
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


## 卡片按哪个颜色上色：音部的颜色（色彩 mockup 的卡片可以换成色彩的颜色）。
func tint_color() -> Color:
	var part: PartData = Catalog.part(clip.part) if clip else null
	return part.color if part else Color.WHITE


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
	return _hovered


## 悬停以来跟着拍子弹了几下（自测用）。
func hover_beats() -> int:
	return _beats


## 扫光现在在哪（自测用；没在扫是 -1 以下或 1 以上）。
func sweep_at() -> float:
	return (_sheen.material as ShaderMaterial).get_shader_parameter(&"sweep")


## 卡片的那一层（跟着拍子鼓一下的是它）。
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
	_hovered = on
	if _hover_tween:
		_hover_tween.kill()
	if _beat_tween:
		_beat_tween.kill()
	_hover_tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_hover_tween.tween_property(_glow, "modulate:a", 1.0 if on else GLOW_IDLE, HOVER_TIME)
	var bright: float = HOVER_BRIGHT if on else 1.0
	_hover_tween.tween_property(_shape, "self_modulate", Color(bright, bright, bright), HOVER_TIME)
	_hover_tween.tween_property(_icon, "scale", Vector2.ONE, HOVER_TIME)
	_beats = 0
	set_process(on)
	if on:
		_sweep()
		# 第一拍等扫光过去一半再弹（一停上去就弹太急）
		_beat_left = SWEEP_TIME * 0.5


## 一道斜光从左扫到右（扫一次）。
func _sweep() -> void:
	var mat: ShaderMaterial = _sheen.material as ShaderMaterial
	if _sweep_tween:
		_sweep_tween.kill()
	_sheen.visible = true
	mat.set_shader_parameter(&"sweep", -0.4)
	_sweep_tween = create_tween()
	_sweep_tween.tween_method(func(v: float) -> void: mat.set_shader_parameter(&"sweep", v), -0.4, 1.4, SWEEP_TIME) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	_sweep_tween.tween_callback(_sheen.hide)


## 悬停时的一拍：光闪一下、卡片亮一下、图标弹一下，再慢慢回来。
func _beat() -> void:
	_beats += 1
	if _beat_tween:
		_beat_tween.kill()
	_glow.modulate.a = 1.0
	_shape.self_modulate = Color(BEAT_BRIGHT, BEAT_BRIGHT, BEAT_BRIGHT)
	_icon.pivot_offset = _icon.size * 0.5
	_icon.scale = Vector2.ONE * BEAT_KICK
	_beat_tween = create_tween().set_parallel().set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	_beat_tween.tween_property(_glow, "modulate:a", BEAT_GLOW_LOW, BEAT_SEC * 0.9)
	_beat_tween.tween_property(_shape, "self_modulate", Color(HOVER_BRIGHT, HOVER_BRIGHT, HOVER_BRIGHT), BEAT_DECAY)
	_beat_tween.tween_property(_icon, "scale", Vector2.ONE, BEAT_DECAY).set_trans(Tween.TRANS_BACK)


func _fit_sheen() -> void:
	var mat: ShaderMaterial = _sheen.material as ShaderMaterial
	mat.set_shader_parameter(&"rect_size", _sheen.size)
	var box: NeonStyleBox = get_theme_stylebox(&"panel", &"TileShape") as NeonStyleBox
	if box:
		mat.set_shader_parameter(&"radius", float(box.corner_radius_top_left))
