class_name NeonTile
extends Control
## 霓虹 mockup 的一张 Clip（Tracklist 的一格、下面 Clip 栏的一张都用它）。节点在 neon_tile.tscn：
## Body（悬停时抬起来的那一层）里有 Glow（外面一圈光）、Shape（卡片的形状和质感）、内容（图标、音部、名字、风格、分）。
## - 颜色：音部数据的颜色按 NeonLook 提亮，Shape 和 Glow 用 self_modulate 上色（形状、光的大小在主题里）；
##   底色亮的话字换成深色。
## - 质感：Shape 上的材质（neon_tile.gdshader）按 NeonLook 的 shine / shade 设。
## - 图标还是占位（音部的头一个字母），正式的从 Flaticon 找来给用户挑。

const HOVER_LIFT := 5.0
const HOVER_TIME := 0.12

var clip: ClipData
## 现在的霓虹色（自测查颜色用）。
var tint: Color = Color.WHITE

var _hover_tween: Tween

@onready var _body: Control = %Body
@onready var _glow: Control = %Glow
@onready var _shape: Control = %Shape


func _ready() -> void:
	add_to_group(&"neon_tile")
	mouse_entered.connect(_set_hover.bind(true))
	mouse_exited.connect(_set_hover.bind(false))
	_shape.resized.connect(_fit_material)
	_fit_material()


func show_clip(c: ClipData, look: NeonLook) -> void:
	clip = c
	var part: PartData = Catalog.part(c.part)
	var genre: GenreData = Catalog.genre(c.genre)
	(%Part as Label).text = part.tag() if part else str(c.part).to_upper()
	(%Letter as Label).text = (%Part as Label).text.left(1)
	(%Name as Label).text = c.title
	(%Genre as Label).text = genre.title if genre else str(c.genre)
	(%Value as Label).text = "+%d" % c.value
	apply_look(look)


func apply_look(look: NeonLook) -> void:
	var part: PartData = Catalog.part(clip.part) if clip else null
	tint = look.neon(part.color if part else Color.WHITE)
	_shape.self_modulate = tint
	_glow.self_modulate = tint
	var ink: Color = look.ink_on(tint)
	for label: Label in [%Part, %Name, %Genre] as Array[Label]:
		label.self_modulate = ink
	var mat: ShaderMaterial = _shape.material as ShaderMaterial
	mat.set_shader_parameter(&"shine", look.shine)
	mat.set_shader_parameter(&"shade", look.shade)


func ink() -> Color:
	return (%Name as Label).self_modulate


func hovered() -> bool:
	return _body.position.y < -0.5


func _fit_material() -> void:
	(_shape.material as ShaderMaterial).set_shader_parameter(&"height", _shape.size.y)


func _set_hover(on: bool) -> void:
	if _hover_tween:
		_hover_tween.kill()
	_hover_tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_hover_tween.tween_property(_body, "position:y", -HOVER_LIFT if on else 0.0, HOVER_TIME)
	_hover_tween.tween_property(_glow, "modulate:a", 1.0 if on else 0.75, HOVER_TIME)
