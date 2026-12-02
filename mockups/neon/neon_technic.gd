extends Control
## 一张 Technic（可以买的、改结算规则的牌），做成一张黑胶唱片（用户 2026-12-02 定的样子：docs/ui/concept_neon_04_technic_vinyl.png）。
## 节点在 neon_technic.tscn：
## - Disc：左边的唱片，shader 画的（neon_vinyl.gdshader：纹路、反光、彩色圆标、外面一圈光），圆标里放图标（Mark）。
## - Pill：唱片压在它的左边的长条（主题的 Technic，NeonStyleBox，角跟着面板的角），上面写名字和效果（Text）。
## 每张牌一个颜色：唱片的圆标和光、长条（self_modulate 染整块）、名字都用它；圆标上的图标用深色。
## 霓虹 mockup 里先拿现有的规则当示例；图标还是占位（名字的头一个字），正式的从 Flaticon 找来给用户挑。

## 圆标上的图标 / 字用这张牌的颜色压暗多少（圆标是亮的，图标用深色才看得清）。
const MARK_DARKEN := 0.78

var tint: Color = Color.WHITE


func show_technic(title: String, text: String, color: Color) -> void:
	tint = color
	(%Pill as CanvasItem).self_modulate = color
	vinyl().set_shader_parameter(&"accent", color)
	(%Letter as Label).text = title.left(1)
	(%Letter as CanvasItem).self_modulate = color.darkened(MARK_DARKEN)
	(%Glyph as CanvasItem).self_modulate = color.darkened(MARK_DARKEN)
	(%TechnicName as Label).text = title
	(%TechnicName as CanvasItem).self_modulate = color.lerp(Color.WHITE, 0.3)
	(%Desc as Label).text = text


## 图标：白色、透明底的贴图（只用形状）。给 null 就回到显示字。
func set_icon(texture: Texture2D) -> void:
	(%Glyph as TextureRect).texture = texture
	(%Glyph as CanvasItem).visible = texture != null
	(%Letter as CanvasItem).visible = texture == null


## 这张唱片的材质（每张牌一份：local_to_scene）。
func vinyl() -> ShaderMaterial:
	return (%Vinyl as CanvasItem).material as ShaderMaterial
