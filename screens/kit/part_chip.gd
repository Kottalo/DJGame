class_name PartChip
extends PanelContainer
## 音部的小牌子（组合表里“要哪些音部”）：底色是音部的颜色，字是音部的大写名，要两个以上写“×2”。节点在 part_chip.tscn。


func show_part(part: PartData, count: int = 1) -> void:
	self_modulate = part.color if part else Color.WHITE
	var tag: String = part.tag() if part else "?"
	(%Tag as Label).text = tag if count <= 1 else "%s ×%d" % [tag, count]
