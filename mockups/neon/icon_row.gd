extends HBoxContainer
## 图标候选的一行（挑图标的预览用）：左边写音部，右边一格一个候选（icon_option.tscn）。节点在 icon_row.tscn。
## 卡片里放的是开局的 Clip 里这个音部的头一张（名字、风格是真的）。

const OPTION := preload("res://mockups/neon/icon_option.tscn")


func show_row(data: Dictionary, look: NeonLook) -> void:
	var part_id := StringName(str(data.get("part", "")))
	var part: PartData = Catalog.part(part_id)
	(%Tag as Label).text = part.tag() if part else str(part_id).to_upper()
	(%Sub as Label).text = part.subtitle if part else ""
	var clip: ClipData = null
	for c: ClipData in Game.crate:
		if c.part == part_id:
			clip = c
			break
	if clip == null:
		return
	for item: Dictionary in data.get("items", []):
		var option: Node = OPTION.instantiate()
		%Options.add_child(option)
		option.show_option(item, clip, look)
