extends PanelContainer
## 一张 Technic（以前叫遗物 / Relic：可以买的、改结算规则的牌）。霓虹 mockup 里先拿现有的规则当示例。
## 节点在 neon_technic.tscn，样子在主题（Technic、TechnicIcon、TechnicName、TechnicText）。
## 整张牌用 self_modulate 染成这张牌的颜色（深色底、描边、里外的光一起染），图标的圆片和名字也用这个颜色。
## 图标还是占位（名字的头一个字），正式的从 Flaticon 找来给用户挑。

var tint: Color = Color.WHITE


func show_technic(title: String, text: String, color: Color) -> void:
	tint = color
	self_modulate = color
	(%Icon as Control).self_modulate = color
	(%Letter as Label).text = title.left(1)
	(%Letter as Label).self_modulate = color.lerp(Color.WHITE, 0.45)
	(%TechnicName as Label).text = title
	(%TechnicName as Label).self_modulate = color.lerp(Color.WHITE, 0.3)
	(%Desc as Label).text = text
