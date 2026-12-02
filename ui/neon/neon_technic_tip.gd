class_name NeonTechnicTip
extends MarginContainer
## Technic 的 tooltip（固定位置：贴在牌旁边，见 ui/tip_layer.gd 的 _tooltip_anchor）。节点在 neon_technic_tip.tscn。
## - 一块霓虹玻璃（主题的 TechnicTip，整块染成这张牌的颜色），上面是名字和一个“TECHNIC”小标签，一道渐隐的线，
##   效果的说明，右下角一颗琥珀色的分数。
## - 外面一圈 margin 留给指向牌的小箭头（%Pointer 画）：tooltip 层摆好以后用 set_side 告诉它在哪边、指向哪一点。
## - 自己画框（tooltip 层的外框这时不画），主题用霓虹的（tooltip 层的外框是项目主题）。

## tag：名字旁边的小标签（Technic 写“TECHNIC”；Clip 的 tooltip 写音部、风格）。
func show_technic(title: String, text: String, points: String, color: Color, tag: String = "TECHNIC") -> void:
	(%Tag as Label).text = tag
	(%Body as CanvasItem).self_modulate = color
	(%TipName as Label).text = title
	(%TipName as CanvasItem).self_modulate = color.lerp(Color.WHITE, 0.35)
	(%Tag as CanvasItem).self_modulate = Color(color.lerp(Color.WHITE, 0.5), 0.75)
	(%Rule as CanvasItem).self_modulate = color
	(%TipText as Label).text = text
	(%TipPoints as Label).text = points
	(%Points as CanvasItem).visible = points != ""
	var pointer: Control = %Pointer
	pointer.tint = color


## 箭头尖到这块 tooltip 的边上还空着多少（四边的 margin 一样）。tooltip 层按这个往牌那边挪，让箭头尖正好碰到牌的边。
func tip_overhang() -> float:
	var pointer: Control = %Pointer
	return get_theme_constant(&"margin_top") - pointer.reach()


## tooltip 层摆好以后叫：side 是 tooltip 在牌的哪边（TipLayer.Side），along 是牌的中间在 tooltip 上的位置（沿那条边，tooltip 自己的坐标）。
func set_side(side: int, along: float) -> void:
	var pointer: Control = %Pointer
	pointer.point(side, along - (get_theme_constant(&"margin_left") if side <= 1 else get_theme_constant(&"margin_top")))
