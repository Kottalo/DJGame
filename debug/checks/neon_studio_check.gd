extends "res://debug/checks/check_base.gd"
## 霓虹 mockup 的无窗口自测：Godot --headless --path . res://mockups/neon_studio.tscn -- --check
## 查：
## - 东西都在 1920×1080 里、字放得下（默认样子、四个旋钮的每一档、调试面板）；
## - Tracklist：4 × 4 格（有 Clip 的是卡片，没有的是虚线框），格子一样大；段头、段得分和格子的列对齐，轨道头和格子的行对齐；
##   段得分和 Scorer 算的一样；
## - Clip 栏：开局的 Clip 都在、一样大、和格子一样高；横着滚，左右边缘渐隐跟着滚动；
## - Technic：三张示例加两个空位，一样大，说明最多两行；
## - 卡片的颜色是音部颜色提亮的，亮的底配深色字；质感参数跟着 NeonLook；
## - 悬停：卡片抬起来，移开放下；
## - 会变的字（分数、段得分）宽度固定，换字旁边不动；
## - 旋钮：发光、质感、角、背景每一档都改到主题的 StyleBox / 材质上，切回来回到原来的值；
## - Ctrl+D 打开的是 mockup 自己的面板，按钮生效，Esc 关上。

var s: Control
var look: NeonLook


func run(scene: Node) -> void:
	s = scene as Control
	look = s.look
	await _frames(4)
	print("[自测] 霓虹 mockup：格子 %d 个，Clip 栏 %d 张" % [s.grid_tiles().size(), s.clip_tiles().size()])
	await _check_layout("默认样子")
	_check_board()
	await _check_clip_bar()
	_check_technics()
	_check_colors()
	await _check_hover()
	await _check_fixed_labels()
	await _check_knobs()
	await _check_debug_panel()
	summary("霓虹 mockup")


func _check_layout(when: String) -> void:
	await _frames(2)
	var off: String = U.off_screen(s)
	ok(off == "没有", "%s：东西都在屏幕里（超出的：%s）" % [when, off])
	var over: String = U.overflow(s)
	ok(over == "没有", "%s：字都放得下（放不下的：%s）" % [when, over])


func _check_board() -> void:
	print("[自测] Tracklist")
	var level: LevelData = s.level
	var cells: Array[Control] = s.grid_tiles()
	ok(cells.size() == level.tracks * level.slots(), "格子 %d 个（%d 轨 × %d 段）" % [cells.size(), level.tracks, level.slots()])
	var tiles: int = 0
	var right: bool = true
	for i: int in cells.size():
		var p: Placement = s.arrangement.at(i / level.slots(), i % level.slots())
		var tile: NeonTile = cells[i] as NeonTile
		tiles += 1 if tile else 0
		right = right and (tile != null) == (p != null) and (tile == null or tile.clip == p.clip)
	ok(right and tiles == s.arrangement.placements.size(), "有 Clip 的格子是卡片（%d 张，对得上编排），空的是虚线框" % tiles)
	var size0: Vector2 = cells[0].size
	var same: bool = cells.all(func(c: Control) -> bool: return c.size.is_equal_approx(size0))
	ok(same and size0.y >= 104.0, "格子一样大：%s" % size0)
	var heads: Array[Node] = s.get_node("%Heads").get_children()
	var scores: Array[Node] = s.get_node("%Scores").get_children()
	var aligned: bool = true
	for slot: int in level.slots():
		var col: Rect2 = cells[slot].get_global_rect()
		for other: Control in [heads[slot], scores[slot]] as Array[Control]:
			var r: Rect2 = other.get_global_rect()
			aligned = aligned and absf(r.position.x - col.position.x) < 0.5 and absf(r.size.x - col.size.x) < 0.5
	ok(aligned, "段头、段得分和格子的列对齐")
	var tracks: Array[Node] = s.get_node("%TrackList").get_children()
	var rows_ok: bool = true
	for track: int in level.tracks:
		var row: Rect2 = cells[track * level.slots()].get_global_rect()
		var r: Rect2 = (tracks[track] as Control).get_global_rect()
		rows_ok = rows_ok and absf(r.get_center().y - row.get_center().y) < 0.5
	ok(rows_ok, "轨道头和格子的行对齐")
	var texts: PackedStringArray = []
	var match_scores: bool = true
	for slot: int in level.slots():
		var t: String = (scores[slot].get_node("%Number") as Label).text
		texts.append(t)
		match_scores = match_scores and t == str(s.result.segments[slot].total)
	ok(match_scores, "段得分和 Scorer 算的一样：%s" % " / ".join(texts))
	var needs: PackedStringArray = []
	for slot: int in level.slots():
		var need: Control = heads[slot].get_node("%Need")
		if need.visible:
			needs.append((heads[slot].get_node("%NeedText") as Label).text)
	ok(needs.size() == level.sections.filter(func(x: SectionData) -> bool: return x.has_need()).size(), "有要求的段挂着标签：%s" % "、".join(needs))


func _check_clip_bar() -> void:
	print("[自测] Clip 栏")
	var tiles: Array[NeonTile] = s.clip_tiles()
	ok(tiles.size() == Game.crate.size(), "开局的 Clip 都在：%d 张" % tiles.size())
	var size0: Vector2 = tiles[0].size
	ok(tiles.all(func(t: NeonTile) -> bool: return t.size.is_equal_approx(size0)), "Clip 栏的卡片一样大：%s" % size0)
	ok(is_equal_approx(size0.y, s.grid_tiles()[0].size.y), "和格子一样高")
	var scroll: NeonHScroll = s.get_node("%ClipScroll")
	var left: CanvasItem = s.get_node("%LeftFade")
	var right: CanvasItem = s.get_node("%RightFade")
	ok(scroll.max_scroll() > 0.0, "放不下，横着滚（能滚 %d 像素）" % int(scroll.max_scroll()))
	ok(left.modulate.a < 0.01 and right.modulate.a > 0.99, "在最左边：左边不渐隐，右边渐隐")
	var at: Vector2 = scroll.get_global_rect().get_center()
	_move(at)
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed = true
	wheel.position = at
	wheel.global_position = at
	get_viewport().push_input(wheel, true)
	# 真的滚轮也是按下、松开一对（只发按下的话，之后的点击都会被当成还按着滚轮，送到滚动框去）
	var release: InputEventMouseButton = wheel.duplicate()
	release.pressed = false
	get_viewport().push_input(release, true)
	await _wait(0.4)
	ok(scroll.scroll_horizontal > 0 and left.modulate.a > 0.99, "滚轮往下：往右滚了 %d，左边渐隐出来" % scroll.scroll_horizontal)
	scroll.scroll_by(100000.0)
	await _wait(0.4)
	ok(right.modulate.a < 0.01, "滚到最右边：右边不渐隐")
	scroll.scroll_horizontal = 0
	await _frames(2)


func _check_technics() -> void:
	print("[自测] Technic")
	var kids: Array[Node] = s.get_node("%Technics").get_children()
	var cards: Array[Node] = kids.filter(func(n: Node) -> bool: return not n is NeonSlot)
	ok(kids.size() == 5 and cards.size() == 3, "三张示例 Technic、两个空位")
	var size0: Vector2 = (kids[0] as Control).size
	ok(kids.all(func(n: Node) -> bool: return (n as Control).size.is_equal_approx(size0)), "一样大：%s" % size0)
	var lines_ok: bool = true
	for card: Node in cards:
		var desc: Label = card.get_node("%Desc")
		lines_ok = lines_ok and desc.get_visible_line_count() <= 2
	ok(lines_ok, "说明最多两行")
	var title: Label = s.get_node("Margin/Rows/TechnicRow/TechnicTab/Text")
	var clip_title: Label = s.get_node("Margin/Rows/ClipArea/ClipTab/Text")
	ok(title.text == "Technic" and clip_title.text == "Clip", "两个栏叫 Technic 和 Clip")


func _check_colors() -> void:
	print("[自测] 颜色和质感")
	var right: bool = true
	var dark: int = 0
	for tile: NeonTile in s.clip_tiles():
		var want: Color = look.neon(Catalog.part(tile.clip.part).color)
		right = right and tile.tint.is_equal_approx(want) and (tile.get_node("%Shape") as CanvasItem).self_modulate.is_equal_approx(want)
		right = right and tile.ink().is_equal_approx(look.ink_on(want))
		dark += 1 if tile.ink() == NeonLook.INK_DARK else 0
	ok(right, "卡片的颜色是音部颜色提亮的，字的深浅按底色挑（深色字 %d 张）" % dark)
	var mat: ShaderMaterial = (s.clip_tiles()[0].get_node("%Shape") as CanvasItem).material as ShaderMaterial
	ok(is_equal_approx(mat.get_shader_parameter(&"shine"), look.shine) and is_equal_approx(mat.get_shader_parameter(&"height"), s.clip_tiles()[0].size.y),
		"卡片材质：高光 %.2f、高度 %d" % [mat.get_shader_parameter(&"shine"), int(mat.get_shader_parameter(&"height"))])


func _check_hover() -> void:
	print("[自测] 悬停")
	var tile: NeonTile = null
	for c: Control in s.grid_tiles():
		if c is NeonTile:
			tile = c
			break
	await _hover(tile.get_global_rect().get_center())
	await _wait(0.25)
	ok(tile.hovered(), "鼠标停在格子里的卡片上：抬起来")
	await _hover(Vector2(960, 1075))
	await _wait(0.25)
	ok(not tile.hovered(), "移开：放下")


func _check_fixed_labels() -> void:
	print("[自测] 会变的字不推动旁边")
	var meter: Control = s.get_node("Margin/Rows/TopBar/ScorePanel/Row/Meter")
	var before: Rect2 = meter.get_global_rect()
	var moved: PackedStringArray = []
	for v: int in [0, 7, 88, 450, 1234]:
		s.set_score(v)
		await _frames(2)
		if not meter.get_global_rect().is_equal_approx(before):
			moved.append(str(v))
	s.set_score(0)
	ok(moved.is_empty(), "分数 0 / 7 / 88 / 450 / 1234：分数条不动（动了的：%s）" % ("没有" if moved.is_empty() else "、".join(moved)))
	var seg: Node = s.get_node("%Scores").get_child(0)
	var caption: Control = seg.get_node("Caption")
	var cap_before: Rect2 = caption.get_global_rect()
	var seg_moved: bool = false
	for v: int in [0, 9, 123]:
		seg.show_score(v)
		await _frames(2)
		seg_moved = seg_moved or not caption.get_global_rect().is_equal_approx(cap_before)
	seg.show_score(s.result.segments[0].total)
	ok(not seg_moved, "段得分换数字：旁边的字不动")
	await _check_layout("分数换过以后")


func _sb(type_name: StringName, item: StringName = &"panel") -> StyleBoxFlat:
	return s.theme.get_stylebox(item, type_name) as StyleBoxFlat


func _check_knobs() -> void:
	print("[自测] 旋钮")
	var board: StyleBoxFlat = _sb(&"NeonBoard")
	var shape: StyleBoxFlat = _sb(&"TileShape")
	var glow_a: float = board.shadow_color.a
	var radius: int = shape.corner_radius_top_left
	s.set_glow(0.0)
	ok(is_zero_approx(board.shadow_color.a) and is_zero_approx(_sb(&"TileGlow").shadow_color.a), "发光关：Tracklist 外框、卡片都不发光")
	s.set_glow(0.5)
	ok(is_equal_approx(board.shadow_color.a, glow_a * 0.5), "发光弱：一半")
	s.set_glow(1.0)
	ok(is_equal_approx(board.shadow_color.a, glow_a), "发光强：回到主题里的值")
	s.set_finish(false)
	var mat: ShaderMaterial = (s.clip_tiles()[0].get_node("%Shape") as CanvasItem).material as ShaderMaterial
	ok(is_zero_approx(mat.get_shader_parameter(&"shine")) and is_zero_approx(mat.get_shader_parameter(&"shade")), "质感平涂：卡片没有高光、不压暗")
	await _check_layout("平涂")
	s.set_finish(true)
	ok(mat.get_shader_parameter(&"shine") > 0.0, "质感渐变：高光回来")
	s.set_corner(NeonLook.CornerStyle.ROUND)
	ok(shape.corner_detail > 1 and shape.corner_radius_top_left == radius, "圆角：卡片角变圆")
	await _check_layout("圆角")
	s.set_corner(NeonLook.CornerStyle.SQUARE)
	ok(shape.corner_radius_top_left == 0 and board.corner_radius_top_left == 0, "直角：卡片、外框没有角")
	var slot: NeonSlot = s.get_tree().get_first_node_in_group(&"neon_slot")
	ok(slot.corner == NeonLook.CornerStyle.SQUARE, "虚线框跟着变直角")
	await _check_layout("直角")
	s.set_corner(NeonLook.CornerStyle.CHAMFER)
	ok(shape.corner_detail == 1 and shape.corner_radius_top_left == radius, "切角：回到主题里的值")
	var bg: ShaderMaterial = (s.get_node("%Bg") as CanvasItem).material as ShaderMaterial
	var haze: float = bg.get_shader_parameter(&"haze_strength")
	var grid: float = bg.get_shader_parameter(&"grid_strength")
	s.set_backdrop(NeonLook.Backdrop.PLAIN)
	ok(is_zero_approx(bg.get_shader_parameter(&"haze_strength")) and is_zero_approx(bg.get_shader_parameter(&"grid_strength")), "背景纯色：没有光晕、网格")
	s.set_backdrop(NeonLook.Backdrop.HAZE)
	ok(is_equal_approx(bg.get_shader_parameter(&"haze_strength"), haze) and is_zero_approx(bg.get_shader_parameter(&"grid_strength")), "背景加光晕：有光晕、没网格")
	s.set_backdrop(NeonLook.Backdrop.GRID)
	ok(is_equal_approx(bg.get_shader_parameter(&"grid_strength"), grid), "背景光晕加网格：都回来")


func _check_debug_panel() -> void:
	print("[自测] 调试面板")
	var overlay: CanvasLayer = get_node("/root/DebugTools").overlay
	_key(KEY_D, true)
	await _wait(0.3)
	var panel: Control = overlay.panel()
	ok(overlay.is_open() and get_tree().paused and panel.has_node("%GlowOff"), "Ctrl+D：打开 mockup 自己的面板，游戏暂停")
	await _check_layout_of(panel, "调试面板")
	ok((panel.get_node("%GlowHigh") as Button).button_pressed and (panel.get_node("%BgGrid") as Button).button_pressed, "按下的按钮对上现在的样子")
	_press(panel.get_node("%GlowOff"))
	await _frames(2)
	ok(is_zero_approx(look.glow) and (panel.get_node("%GlowOff") as Button).button_pressed, "按“发光 关”：生效")
	_press(panel.get_node("%CornerRound"))
	await _frames(2)
	ok(look.corner == NeonLook.CornerStyle.ROUND, "按“圆角”：生效")
	_press(panel.get_node("%GlowHigh"))
	_press(panel.get_node("%CornerCut"))
	await _frames(2)
	_key(KEY_ESCAPE)
	await _wait(0.3)
	ok(not overlay.is_open() and not get_tree().paused, "Esc：关上，游戏接着跑")


func _check_layout_of(root: Control, what: String) -> void:
	await _frames(2)
	var off: String = U.off_screen(root)
	ok(off == "没有", "%s：在屏幕里（超出的：%s）" % [what, off])
	var over: String = U.overflow(root)
	ok(over == "没有", "%s：字都放得下（放不下的：%s）" % [what, over])
