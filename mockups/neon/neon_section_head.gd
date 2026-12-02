extends PanelContainer
## Tracklist 一段的段头（霓虹 mockup）：黄色横条写段名，有要求的段在右边挂一个粉色标签“要 Trance · Lead”。
## 节点在 neon_section_head.tscn，样子在主题（SectionHead、SectionName、NeedTag、NeedText）。


func show_section(section: SectionData) -> void:
	(%Name as Label).text = section.title()
	(%Need as Control).visible = section.has_need()
	(%NeedText as Label).text = "要 %s" % section.need_text()
