extends "res://debug/checks/check_base.gd"
## 色彩 mockup 的无窗口自测：Godot --headless --path . res://mockups/color_studio.tscn -- --check
## 查：
## - 每一套色彩 × 每一种显示（还有三种组合），东西都在 1920×1080 里、字放得下；
## - 卡片：一开始的色彩照 CLIP_SWATCH；每种显示只开它那一样（名字行 / 色条 / 角标 / 外圈光 / 底色），颜色和名字对得上；
##   角标在卡片里、不压着分数章、跟着字的长短；原来写风格的那一行一直藏着；不分色彩时卡片上什么色彩都不显示；
## - 图例：四格一样大、名字和颜色对得上；不分色彩只有一格（没有圆点、没有 tooltip）；
##   tooltip 固定贴在格子下面，写的是这种色彩听起来怎样，移开收起；
## - 点卡片：换成下一种色彩（Tracklist 和 Clip 栏都行），段上的组合跟着变：同色（至少 3 张一种）亮成那种颜色、四色齐亮；
##   “段上的色彩组合”只有同色 / 只有四色齐时另一块不显示；
## - 段的要求：对上绿、没对上红；点鼓换色彩能对上；不分色彩时只看音部；
## - 会变的东西不挪别人：✓ / ✗ 换了段名不动，组合小牌亮暗换了不动；
## - Ctrl+D 打开的是这个 mockup 自己的面板，按钮生效，Esc 关上。

const ColorTile := preload("res://mockups/colors/color_tile.gd")
const SET_B := 1
const SET_D := 3

var s: Control


func run(scene: Node) -> void:
	s = scene as Control
	await _frames(4)
	print("[自测] 色彩 mockup：色彩卡片 %d 张，图例 %d 格" % [s.color_tiles().size(), s.get_node("%Technics").get_child_count()])
	await _check_layouts()
	_check_start_colors()
	await _check_shows()
	await _check_legend()
	await _check_legend_tip()
	await _check_clicks_and_combos()
	await _check_needs()
	await _check_fixed()
	await _check_debug_panel()
	summary("色彩 mockup")


func _reset(set_index: int = SET_B, show: int = ColorTile.Show.LINE) -> void:
	s.set_identity(set_index)
	s.set_show(show)
	s.set_combo(s.Combo.BOTH)
	s.reset_colors()
	await _frames(2)


func _check_layouts() -> void:
	print("[自测] 每一档都放得下")
	var bad: PackedStringArray = []
	var tried: int = 0
	for set_index: int in s.SETS.size():
		for show: int in ColorTile.Show.size():
			s.set_identity(set_index)
			s.set_show(show)
			s.demo_combos()
			await _frames(2)
			tried += 1
			var off: String = U.off_screen(s)
			var over: String = U.overflow(s)
			if off != "没有" or over != "没有":
				bad.append("色彩 %d / 显示 %d：超出 %s，放不下 %s" % [set_index, show, off, over])
	for combo: int in 3:
		s.set_combo(combo)
		await _frames(2)
		tried += 1
		if U.off_screen(s) != "没有" or U.overflow(s) != "没有":
			bad.append("组合 %d" % combo)
	ok(bad.is_empty(), "%d 档都在屏幕里、字都放得下%s" % [tried, "" if bad.is_empty() else "（不行的：%s）" % "；".join(bad)])
	await _reset()


func _check_start_colors() -> void:
	print("[自测] 一开始的色彩")
	var tiles: Array = s.color_tiles()
	var wrong: PackedStringArray = []
	for tile: ColorTile in tiles:
		if tile.swatch != int(s.CLIP_SWATCH.get(tile.clip.id, -1)):
			wrong.append(tile.clip.title)
	var expected: int = s.arrangement.placements.size() + Game.crate.size()
	ok(tiles.size() == expected and wrong.is_empty(), "%d 张卡片（Tracklist + Clip 栏）都照 CLIP_SWATCH 上了色彩（不对的：%s）" % [tiles.size(), ", ".join(wrong)])


func _check_shows() -> void:
	print("[自测] 卡片上怎么显示")
	var colors: MockColorSet = s.SETS[SET_B]
	var look: NeonLook = s.look
	var names: Array[String] = ["名字行", "色条", "角标", "外圈光", "底色"]
	for show: int in ColorTile.Show.size():
		await _reset(SET_B, show)
		var wrong: PackedStringArray = []
		for tile: ColorTile in s.color_tiles():
			var c: Color = colors.colors[tile.swatch]
			var line: bool = _shown(tile, "%ColorRow")
			var bar: bool = _shown(tile, "%Bar")
			var badge: bool = _shown(tile, "%BadgeRow")
			var ring: bool = _shown(tile, "%Ring")
			var expect: Array = [show == ColorTile.Show.LINE, show == ColorTile.Show.BAR, show == ColorTile.Show.BADGE, show == ColorTile.Show.GLOW]
			if [line, bar, badge, ring] != expect or _shown(tile, "%Genre"):
				wrong.append("%s 开错了" % tile.clip.title)
				continue
			match show:
				ColorTile.Show.LINE:
					if (tile.get_node("%ColorName") as Label).text != colors.names[tile.swatch] or not _same(tile.get_node("%Dot"), c):
						wrong.append("%s 名字行" % tile.clip.title)
				ColorTile.Show.BAR:
					var bar_rect: Rect2 = (tile.get_node("%Bar") as Control).get_global_rect()
					if not _same(tile.get_node("%Bar"), c) or not tile.get_global_rect().encloses(bar_rect) \
							or bar_rect.end.x > (tile.get_node("%Icon") as Control).get_global_rect().position.x:
						wrong.append("%s 色条" % tile.clip.title)
				ColorTile.Show.BADGE:
					var plate: Control = tile.get_node("%Badge")
					var r: Rect2 = plate.get_global_rect()
					var points: Rect2 = (tile.get_node("%Value") as Control).get_parent().get_global_rect()
					if (tile.get_node("%BadgeText") as Label).text != colors.names[tile.swatch] or not _same(plate, c) \
							or not tile.get_global_rect().encloses(r) or r.intersects(points) \
							or absf(plate.size.x - plate.get_combined_minimum_size().x) > 0.5:
						wrong.append("%s 角标" % tile.clip.title)
				ColorTile.Show.GLOW:
					var glow: NeonStyleBox = tile.glow_box()
					var want: Color = look.paint(c).glow
					if not _same(tile.get_node("%Ring"), c) or not Color(glow.glow_color, 1.0).is_equal_approx(Color(want, 1.0)):
						wrong.append("%s 外圈光" % tile.clip.title)
				ColorTile.Show.FILL:
					if not tile.paint.top.is_equal_approx(look.paint(c).top):
						wrong.append("%s 底色" % tile.clip.title)
		ok(wrong.is_empty(), "%s：每张卡片只开这一样，颜色、名字对得上；原来写风格的那行藏着（不对的：%s）" % [names[show], ", ".join(wrong)])
	# 不分色彩：卡片上什么都不显示，底色还是音部色
	var plain: PackedStringArray = []
	for show: int in ColorTile.Show.size():
		await _reset(SET_D, show)
		for tile: ColorTile in s.color_tiles():
			var part: PartData = Catalog.part(tile.clip.part)
			if _shown(tile, "%ColorRow") or _shown(tile, "%Bar") or _shown(tile, "%BadgeRow") or _shown(tile, "%Ring") \
					or not tile.paint.top.is_equal_approx(s.look.paint(part.color).top):
				plain.append("%s（显示 %d）" % [tile.clip.title, show])
	ok(plain.is_empty(), "不分色彩：每种显示下卡片上都没有色彩，底色是音部色（不对的：%s）" % ", ".join(plain))
	await _reset()


func _check_legend() -> void:
	print("[自测] 图例")
	for set_index: int in s.SETS.size():
		s.set_identity(set_index)
		await _frames(2)
		var colors: MockColorSet = s.SETS[set_index]
		var cells: Array[Node] = s.get_node("%Technics").get_children()
		if not colors.has_colors():
			var note: Control = cells[0] if cells.size() == 1 else null
			ok(note != null and not _shown(note, "%Dot") and note.tooltip_text == "", "%s：只有一格说明，没有圆点和 tooltip" % colors.title)
			continue
		var right: bool = cells.size() == colors.count()
		var size0: Vector2 = (cells[0] as Control).size
		for i: int in cells.size():
			var cell: Control = cells[i]
			right = right and (cell.get_node("%Name") as Label).text == colors.names[i] and _same(cell.get_node("%Dot"), colors.colors[i]) \
				and absf(cell.size.x - size0.x) <= 1.0 and is_equal_approx(cell.size.y, size0.y) and cell.tooltip_text == colors.sounds[i]
		ok(right, "%s：%d 格一样大（%s，分剩下的像素差 1 以内），名字、颜色、tooltip 对得上" % [colors.title, cells.size(), size0])
	await _reset()


func _check_legend_tip() -> void:
	print("[自测] 图例的 tooltip")
	var tips: Node = Game.get_node("TipLayer")
	var cell: Control = s.get_node("%Technics").get_child(1)
	var rect: Rect2 = cell.get_global_rect()
	await _hover(rect.get_center())
	await _wait(0.75)
	var shown: bool = tips.showing() and tips.anchored() and tips.shown_text() == cell.tooltip_text
	ok(shown, "停在 Darksynth 那一格：出来的是固定位置的 tooltip，写的是它的声音")
	if shown:
		var frame: Control = tips.frame()
		var tip: Node = frame.get_child(0)
		var body: Rect2 = (tip.get_node("%Body") as Control).get_global_rect()
		ok((tip.get_node("%TipName") as Label).text == cell.title and (tip.get_node("%Tag") as Label).text == "色彩"
			and tips.side() == 0 and body.position.y >= rect.end.y and Rect2(Vector2.ZERO, Vector2(1920, 1080)).encloses(frame.get_global_rect()),
			"tooltip 贴在格子下面、在屏幕里，名字对、小标签写“色彩”")
	await _hover(Vector2(960, 1075))
	await _wait(0.25)
	ok(not tips.showing(), "移开：收起")


func _check_clicks_and_combos() -> void:
	print("[自测] 点卡片换色彩、段上的组合")
	await _reset()
	var colors: MockColorSet = s.SETS[SET_B]
	var combos: Array[Node] = s.get_node("%Scores").get_children()
	var outro: Array = s.column_tiles(3)
	var odd: ColorTile = null
	for tile: ColorTile in outro:
		if tile.swatch != (outro[0] as ColorTile).swatch:
			odd = tile
	ok(outro.size() == 3 and odd != null and not combos[3].same_lit(), "尾声：三张不是同一种，同色暗着")
	if odd == null:
		return
	var before: int = odd.swatch
	var target: int = (outro[0] as ColorTile).swatch
	var clicks: int = 0
	while odd.swatch != target and clicks < 4:
		_press(odd)
		await _frames(2)
		clicks += 1
	ok(clicks == posmod(target - before, colors.count()) and odd.swatch == target, "点一下换下一种（点了 %d 下，从 %d 到 %d）" % [clicks, before, target])
	ok(combos[3].same_lit() and _same(combos[3].get_node("%Same"), colors.colors[target]) and not combos[3].all_lit(),
		"三张都是 %s：同色亮成它的颜色" % colors.names[target])
	_press(odd)
	await _frames(2)
	ok(not combos[3].same_lit(), "再点一下，不是同一种了：同色暗回去")
	s.demo_combos()
	await _frames(2)
	ok(combos[1].all_lit() and not combos[1].same_lit(), "铺垫四张四种：四色齐亮")
	_press(s.column_tiles(1)[0])
	await _frames(2)
	ok(not combos[1].all_lit(), "铺垫换掉一张，有两张一样了：四色齐暗回去")
	var row_tile: ColorTile = s.get_node("%ClipRow").get_child(0)
	var row_before: int = row_tile.swatch
	_press(row_tile)
	await _frames(2)
	ok(row_tile.swatch == (row_before + 1) % colors.count(), "Clip 栏的卡片也能点着换")
	s.set_combo(s.Combo.SAME)
	await _frames(2)
	ok(_shown(combos[0], "%Same") and not _shown(combos[0], "%All"), "只有同色：四色齐那块不显示")
	s.set_combo(s.Combo.ALL)
	await _frames(2)
	ok(not _shown(combos[0], "%Same") and _shown(combos[0], "%All"), "只有四色齐：同色那块不显示")
	s.set_identity(SET_D)
	await _frames(2)
	ok(not _shown(combos[0], "%Same") and not _shown(combos[0], "%All") and not _shown(combos[0], "%Caption")
		and (combos[0] as Control).size.y >= 36.0, "不分色彩：组合那一行空着，高度留着")
	await _reset()


func _check_needs() -> void:
	print("[自测] 段的要求")
	await _reset()
	var heads: Array[Node] = s.get_node("%Heads").get_children()
	var colors: MockColorSet = s.SETS[SET_B]
	ok(not _shown(heads[0], "%Need") and not _shown(heads[3], "%Need"), "前奏、尾声没有要求")
	ok(heads[1].met() and (heads[1].get_node("%NeedText") as Label).text == "%s · Lead" % colors.names[0]
		and _same(heads[1].get_node("%Dot"), colors.colors[0]), "铺垫要 %s · Lead：超锯齿是 %s，对上了（绿）" % [colors.names[0], colors.names[0]])
	ok(not heads[2].met() and (heads[2].get_node("%Mark") as Label).text == "✗", "高潮要 %s · Drum：阿门碎拍是 %s，没对上（红、✗）" % [colors.names[1], colors.names[3]])
	var drum: ColorTile = null
	for tile: ColorTile in s.column_tiles(2):
		if tile.clip.part == &"drum":
			drum = tile
	while drum and drum.swatch != 1:
		_press(drum)
		await _frames(2)
	ok(heads[2].met() and (heads[2].get_node("%Mark") as Label).text == "✓", "点鼓换成 %s：对上了（绿、✓）" % colors.names[1])
	s.set_identity(SET_D)
	await _frames(2)
	s.reset_colors()
	await _frames(2)
	ok(heads[2].met() and not _shown(heads[2], "%Dot") and (heads[2].get_node("%NeedText") as Label).text == "Drum",
		"不分色彩：只写“要 Drum”、没有色点，有鼓就算对上")
	await _reset()


func _check_fixed() -> void:
	print("[自测] 会变的东西不挪别人")
	await _reset()
	var head: Node = s.get_node("%Heads").get_child(2)
	var name_label: Control = head.get_node("%Name")
	var before: Rect2 = name_label.get_global_rect()
	var drum: ColorTile = null
	for tile: ColorTile in s.column_tiles(2):
		if tile.clip.part == &"drum":
			drum = tile
	var flips: int = 0
	var moved: bool = false
	while flips < 4:
		_press(drum)
		await _frames(2)
		flips += 1
		moved = moved or not name_label.get_global_rect().is_equal_approx(before)
	ok(not moved, "高潮的要求 ✓ / ✗ 来回换了 %d 次，段名一直没动" % flips)
	var combo: Node = s.get_node("%Scores").get_child(3)
	var chips: Array[Rect2] = [(combo.get_node("%Same") as Control).get_global_rect(), (combo.get_node("%All") as Control).get_global_rect()]
	var odd: ColorTile = s.column_tiles(3)[2]
	var lit_seen: bool = false
	moved = false
	for i: int in 4:
		_press(odd)
		await _frames(2)
		lit_seen = lit_seen or combo.same_lit()
		moved = moved or not (combo.get_node("%Same") as Control).get_global_rect().is_equal_approx(chips[0]) \
			or not (combo.get_node("%All") as Control).get_global_rect().is_equal_approx(chips[1])
	ok(lit_seen and not moved, "尾声的同色亮了又暗，两块小牌一直没动")
	await _reset()


func _check_debug_panel() -> void:
	print("[自测] 调试面板")
	await _reset()
	var overlay: CanvasLayer = get_node("/root/DebugTools").overlay
	_key(KEY_D, true)
	await _wait(0.3)
	var panel: Control = overlay.panel()
	ok(overlay.is_open() and get_tree().paused and panel.has_node("%SetA"), "Ctrl+D：打开色彩 mockup 自己的面板，游戏暂停")
	await _frames(2)
	ok(U.off_screen(panel) == "没有" and U.overflow(panel) == "没有", "面板在屏幕里、字放得下（超出：%s；放不下：%s）" % [U.off_screen(panel), U.overflow(panel)])
	ok((panel.get_node("%SetB") as Button).button_pressed and (panel.get_node("%ShowLine") as Button).button_pressed
		and (panel.get_node("%ComboBoth") as Button).button_pressed, "按下的按钮对上现在的样子")
	_press(panel.get_node("%SetC"))
	_press(panel.get_node("%ShowBadge"))
	_press(panel.get_node("%ComboSame"))
	await _frames(2)
	ok(s.set_index == 2 and s.show_mode == ColorTile.Show.BADGE and s.combo_mode == s.Combo.SAME
		and (s.get_node("%Technics").get_child(0).get_node("%Name") as Label).text == (s.SETS[2] as MockColorSet).names[0],
		"按“夜晚时段”“角标”“只有同色”：都生效，图例换成夜晚时段")
	var tile: ColorTile = s.column_tiles(3)[2]
	tile.set_color(s.current_set(), tile.swatch + 1, tile.show_mode, s.look)
	_press(panel.get_node("%Reset"))
	await _frames(2)
	ok(tile.swatch == int(s.CLIP_SWATCH[tile.clip.id]), "按“卡片换回原来的色彩”：换回去了")
	_key(KEY_ESCAPE)
	await _wait(0.3)
	ok(not overlay.is_open() and not get_tree().paused, "Esc：关上，游戏接着跑")
	await _reset()


# ---------- 小工具 ----------

func _shown(root: Node, path: String) -> bool:
	return (root.get_node(path) as CanvasItem).is_visible_in_tree()


func _same(item: Node, color: Color) -> bool:
	return (item as CanvasItem).self_modulate.is_equal_approx(color)
