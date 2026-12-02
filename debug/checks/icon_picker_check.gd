extends "res://debug/checks/check_base.gd"
## 图标候选预览的无窗口自测：
##   Godot --headless --path . res://mockups/icon_picker.tscn -- --icons <清单.json> --check
## 查：清单里的每一行、每个候选都摆出来了，图读得进来，放大的那格和卡片里都换上了图标；东西都在 1920×1080 里、字放得下；
## 候选的格子一样大。没带 --icons（或者清单里的图不在了：候选图不进仓库）就只查空画面不报错。


func run(scene: Node) -> void:
	var s: Control = scene as Control
	await _frames(4)
	var rows: Array[Node] = s.rows()
	print("[自测] 图标候选：%d 行" % rows.size())
	var off: String = U.off_screen(s)
	ok(off == "没有", "东西都在屏幕里（超出的：%s）" % off)
	var over: String = U.overflow(s)
	ok(over == "没有", "字都放得下（放不下的：%s）" % over)
	if rows.is_empty():
		ok(true, "没带清单：空画面")
		summary("图标候选")
		return
	var options: int = 0
	var missing: PackedStringArray = []
	var size0 := Vector2.ZERO
	var same: bool = true
	for row: Node in rows:
		var tag: String = (row.get_node("%Tag") as Label).text
		for option: Node in row.get_node("%Options").get_children():
			options += 1
			var letter: String = (option.get_node("%Letter") as Label).text
			var tile: NeonTile = option.get_node("%Tile")
			if (option.get_node("%Big") as TextureRect).texture == null or not tile.has_icon():
				missing.append("%s %s" % [tag, letter])
			var size: Vector2 = (option as Control).size
			if size0 == Vector2.ZERO:
				size0 = size
			same = same and size.is_equal_approx(size0)
	ok(missing.is_empty(), "%d 个候选的图都读进来了，卡片里换上了图标（没有的：%s）" % [options, "没有" if missing.is_empty() else "、".join(missing)])
	ok(same, "候选的格子一样大：%s" % size0)
	var first: NeonTile = rows[0].get_node("%Options").get_child(0).get_node("%Tile")
	ok(not (first.get_node("%Letter") as Control).visible and (first.get_node("%Glyph") as CanvasItem).self_modulate.is_equal_approx(first.paint.letter),
		"有图标的卡片不显示占位的字母，图标的颜色跟着卡片的字")
	summary("图标候选")
