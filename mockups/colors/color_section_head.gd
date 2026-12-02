extends PanelContainer
## 色彩 mockup 的段头：段名，有要求的段右边挂一个标签“✓ 要 ● Outrun · Lead”（色点是那种色彩的颜色）。
## 对上了是绿的（主题的 NeedTagOk）、没对上是红的（NeedTagFail）。✓ / ✗ 那一格宽度固定，换了旁边不动。
## 不分色彩时只写“要 Lead”，没有色点。节点在 color_section_head.tscn。


## need_part：要的音部名字（空的：这一段没有要求）；color_name 空的：不分色彩。
func show_section(title: String, need_part: String, color_name: String, color: Color, met: bool) -> void:
	(%Name as Label).text = title
	(%Need as Control).visible = need_part != ""
	(%Dot as CanvasItem).visible = color_name != ""
	(%Dot as CanvasItem).self_modulate = color
	(%NeedText as Label).text = need_part if color_name == "" else "%s · %s" % [color_name, need_part]
	(%Need as Control).theme_type_variation = &"NeedTagOk" if met else &"NeedTagFail"
	(%Mark as Label).text = "✓" if met else "✗"


func met() -> bool:
	return (%Need as Control).theme_type_variation == &"NeedTagOk"
