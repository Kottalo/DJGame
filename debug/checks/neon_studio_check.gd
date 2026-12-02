extends "res://debug/checks/check_base.gd"
## 霓虹 mockup 的无窗口自测：Godot --headless --path . res://mockups/neon_studio.tscn -- --check
## 查：
## - 东西都在 1920×1080 里、字放得下（默认样子、四个旋钮的每一档、调试面板）；
## - Tracklist：4 × 4 格（有 Clip 的是卡片，没有的是虚线框），格子一样大；段头、段得分和格子的列对齐，轨道头和格子的行对齐；
##   段得分和 Scorer 算的一样；
## - Clip 栏：开局的 Clip 都在、一样大、和格子一样高；横着滚，左右边缘渐隐跟着滚动；
## - Technic：三张示例加两个空位，一样大；牌上只有名字、一行放得下、留白够；长条固定圆角；唱片在牌里、每张唱片的颜色不同，
##   空位是唱片样子的；tooltip 固定贴在牌下面、不跟鼠标、内容对得上，靠边时换方向 / 挪回屏幕；
## - NeonStyleBox：画出来的网格对得上（点、颜色一样多，序号不越界），光不超出 glow_size，光是越往外淡得越慢的曲线（不是线性）；
## - Clip 卡片：圆角，颜色按音部算（NeonLook.paint），亮的底配深色字，同音部的卡片共用一份 StyleBox；
## - 悬停：卡片不抬起来，光亮起来，移开淡回去；
## - 会变的字（分数、段得分）宽度固定，换字旁边不动；
## - 旋钮：发光、Clip 卡片（渐变 / 平涂 / 深色）、面板的角、背景每一档都改到主题的 StyleBox / 材质上，切回来回到原来的值；
##   面板的角怎么切，Clip 卡片和 Tracklist 的空格都还是圆角；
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
	_check_icons()
	_check_style_box()
	_check_colors()
	await _check_hover()
	await _check_technic_tip()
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
	var name_only: bool = true
	var apart: bool = true
	var inside: bool = true
	var colors: Array[Color] = []
	for card: Node in cards:
		var name_label: Label = card.get_node("%TechnicName")
		name_only = name_only and card.get_node_or_null("%Desc") == null and name_label.get_line_count() == 1 \
			and name_label.get_theme_font(&"font").get_string_size(name_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
				name_label.get_theme_font_size(&"font_size")).x <= name_label.size.x
		var disc: Rect2 = (card.get_node("%Disc") as Control).get_global_rect()
		var text: Rect2 = (card.get_node("%Text") as Control).get_global_rect()
		var pill: Rect2 = (card.get_node("%Pill") as Control).get_global_rect()
		# 留白：字离唱片至少 12，离长条右边至少 16，上下在长条里。
		apart = apart and text.position.x >= disc.end.x + 12.0 and text.end.x <= pill.end.x - 16.0 \
			and text.position.y >= pill.position.y and text.end.y <= pill.end.y
		inside = inside and (card as Control).get_global_rect().encloses(disc) and disc.position.x < pill.position.x
		var accent: Color = card.vinyl().get_shader_parameter(&"accent")
		colors.append(accent)
	ok(name_only, "牌上只有名字，一行放得下（不靠省略号）")
	ok(apart and inside, "唱片在牌里、压在长条的左边；名字离唱片、长条的边都留了白")
	var pill: Control = cards[0].get_node("%Pill")
	var pill_box: NeonStyleBox = pill.get_theme_stylebox(&"panel") as NeonStyleBox
	ok(pill_box.corner_style == NeonStyleBox.CornerStyle.ROUND and pill_box.corner_radius_top_right >= pill.size.y * 0.5
		and pill_box.corner_radius_bottom_right >= pill.size.y * 0.5, "长条两头是半圆的圆头")
	ok(colors.size() == 3 and colors[0] != colors[1] and colors[1] != colors[2] and colors[0] != colors[2],
		"每张唱片一份材质，颜色各不相同")
	var slots: Array[Node] = kids.filter(func(n: Node) -> bool: return n is NeonSlot)
	ok(slots.all(func(n: Node) -> bool: return (n as NeonSlot).record and not (n as NeonSlot).follows_panel),
		"空位是唱片样子的（虚线长条 + 虚线圆），固定圆角")


## Technic 的 tooltip：鼠标停在牌上，tooltip 贴在牌下面（不跟着鼠标），箭头指着牌，说明和分数对得上；移开收起。
## 摆放的规则（place_beside）另外拿几个靠边的位置查：放不下就换方向，沿边挪回屏幕里。
func _check_technic_tip() -> void:
	print("[自测] Technic 的 tooltip")
	var tips: Node = Game.get_node("TipLayer")
	var card: Control = s.get_node("%Technics").get_child(0)
	var rect: Rect2 = card.get_global_rect()
	await _hover(rect.get_center() + Vector2(40, 0))
	await _wait(0.75)
	var frame: Control = tips.frame()
	var shown: bool = tips.showing() and tips.anchored() and tips.shown_text() == card.tooltip_text
	ok(shown and card.hovered(), "停在牌上：出来的是固定位置的 tooltip，牌亮起来")
	if not shown:
		return
	var box: Rect2 = frame.get_global_rect()
	var tip: Node = frame.get_child(0)
	var body: Rect2 = (tip.get_node("%Body") as Control).get_global_rect()
	# 箭头尖碰到牌的下边（压进去不超过 2、离开不超过 0.5），框本身在牌下面。
	var gap: float = (body.position.y - (tip.get_node("%Pointer") as Control).reach()) - rect.end.y
	ok(tips.side() == 0 and body.position.y >= rect.end.y and gap <= 0.5 and gap >= -2.0
		and absf(box.get_center().x - rect.get_center().x) < 1.5,
		"贴在牌下面、对齐牌的中间，箭头尖碰到牌（差 %.1f；框 %s，牌 %s）" % [gap, body, rect])
	ok(Rect2(Vector2.ZERO, Vector2(1920, 1080)).encloses(box), "tooltip 在屏幕里")
	ok((tip.get_node("%TipName") as Label).text == card.title and (tip.get_node("%TipPoints") as Label).text == card.points,
		"tooltip 写的是这张牌的名字、说明和分数")
	await _hover(rect.get_center() + Vector2(-30, 4))
	await _frames(2)
	ok(frame.get_global_rect().position.is_equal_approx(box.position), "鼠标在牌上挪动，tooltip 不跟着动")
	await _hover(Vector2(960, 1075))
	await _wait(0.25)
	ok(not tips.showing() and not card.hovered(), "移开：收起，牌暗回去")
	var screen := Vector2(1920, 1080)
	var size := Vector2(380, 180)
	var low: Dictionary = TipLayer.place_beside(Rect2(800, 950, 300, 104), size, screen, 0, 2.0, 8.0)
	ok(low.side == 1, "牌在最下面：tooltip 换到上面")
	var corner: Dictionary = TipLayer.place_beside(Rect2(1800, 20, 110, 104), size, screen, 0, 2.0, 8.0)
	ok(corner.side == 0 and is_equal_approx((corner.pos as Vector2).x, screen.x - size.x - 8.0), "牌在右上角：还在下面，往左挪回屏幕")
	var tall: Dictionary = TipLayer.place_beside(Rect2(1700, 0, 200, 1080), size, screen, 0, 2.0, 8.0)
	ok(tall.side == 3, "上下都放不下、右边也放不下：放左边")
	var title: Label = s.get_node("Margin/Rows/TechnicRow/TechnicTab/Text")
	var clip_title: Label = s.get_node("Margin/Rows/ClipArea/ClipTab/Text")
	ok(title.text == "Technic" and clip_title.text == "Clip", "两个栏叫 Technic 和 Clip")


## 音部有图标的（PartData.icon），它的 Clip 卡片显示图标、不显示字母；没有图标的还是字母。
func _check_icons() -> void:
	print("[自测] 音部图标")
	var wrong: PackedStringArray = []
	var with_icon: int = 0
	for node: Node in s.clip_tiles() + s.grid_tiles():
		var tile := node as NeonTile
		if tile == null:
			continue
		var part: PartData = Catalog.part(tile.clip.part)
		var want: bool = part != null and part.icon != null
		if want:
			with_icon += 1
		if tile.has_icon() != want or (tile.get_node("%Letter") as CanvasItem).visible == want:
			wrong.append(tile.clip.title)
	ok(with_icon > 0 and wrong.is_empty(), "有图标的音部 %d 张卡片显示图标，其余显示字母（不对的：%s）" % [
		with_icon, "没有" if wrong.is_empty() else "、".join(wrong)])


func _check_style_box() -> void:
	print("[自测] NeonStyleBox")
	var glow: NeonStyleBox = _sb(&"TileGlow")
	var rect := Rect2(0, 0, 320, 104)
	var worst: String = ""
	for box: NeonStyleBox in s.neon_boxes():
		var mesh: Array = box.call(&"_build", rect)
		var pts: PackedVector2Array = mesh[0]
		var cols: PackedColorArray = mesh[1]
		var idx: PackedInt32Array = mesh[2]
		var reach: float = maxf(box.glow_size, box.ring_gap + box.ring_width if box.ring_width > 0.0 else 0.0) + box.aa + 0.01
		var bounds: Rect2 = rect.grow(reach)
		var inside: bool = true
		for p: Vector2 in pts:
			inside = inside and bounds.has_point(p)
		var in_range: bool = true
		for i: int in idx:
			in_range = in_range and i >= 0 and i < pts.size()
		if pts.size() != cols.size() or idx.size() % 3 != 0 or idx.is_empty() or not inside or not in_range:
			worst = "%s 点 %d 颜色 %d 序号 %d 范围内 %s" % [box.resource_path, pts.size(), cols.size(), idx.size(), inside]
	ok(worst == "", "主题里 %d 个 NeonStyleBox 的网格都对得上，不超出该画的范围（%s）" % [s.neon_boxes().size(), "都对" if worst == "" else worst])
	# 光的曲线：一半远的地方已经淡到不到四分之一（线性的话是一半）
	var mesh: Array = glow.call(&"_build", rect)
	var pts: PackedVector2Array = mesh[0]
	var cols: PackedColorArray = mesh[1]
	var edge_a: float = 0.0
	var mid_a: float = -1.0
	for i: int in pts.size():
		var out: float = -pts[i].y
		if absf(pts[i].x - glow.corner_radius_top_left) < 0.01 and out >= 0.0:
			if out < 0.01:
				edge_a = maxf(edge_a, cols[i].a)
			elif absf(out - glow.glow_size * 0.5) < glow.glow_size * 0.12:
				mid_a = maxf(mid_a, cols[i].a)
	ok(edge_a > 0.0 and mid_a >= 0.0 and mid_a < edge_a * 0.3, "光往外淡得快：贴边 %.2f，一半远的地方 %.3f（不是线性的色带）" % [edge_a, mid_a])


func _check_colors() -> void:
	print("[自测] Clip 卡片的颜色")
	var right: bool = true
	var rounded: bool = true
	var dark: int = 0
	var boxes: Dictionary = {}
	for tile: NeonTile in s.clip_tiles():
		var want: NeonLook.Paint = look.paint(Catalog.part(tile.clip.part).color)
		var shape: NeonStyleBox = tile.shape_box()
		right = right and shape.fill_top.is_equal_approx(want.top) and shape.fill_bottom.is_equal_approx(want.bottom)
		right = right and Color(tile.glow_box().glow_color, 1.0).is_equal_approx(want.glow)
		right = right and (tile.get_node("%Name") as Label).self_modulate.is_equal_approx(want.ink)
		rounded = rounded and shape.corner_style == NeonStyleBox.CornerStyle.ROUND and shape.corner_radius_top_left >= 8
		dark += 1 if want.ink == NeonLook.INK_DARK else 0
		boxes[shape] = true
	ok(right, "卡片的底色、光、字的颜色都是按音部算的（深色字 %d 张，白字 %d 张）" % [dark, s.clip_tiles().size() - dark])
	ok(rounded, "Clip 卡片是圆角")
	var parts: Dictionary = {}
	for clip: ClipData in Game.crate:
		parts[clip.part] = true
	ok(boxes.size() == parts.size(), "同音部的卡片共用一份 StyleBox（%d 种音部，%d 份）" % [parts.size(), boxes.size()])
	var flat: NeonStyleBox = s.clip_tiles()[0].shape_box()
	ok(look.tile == NeonLook.Tile.FLAT and flat.fill_top.is_equal_approx(flat.fill_bottom),
		"默认是平涂（用户定的）：上下一个颜色（%s）" % flat.fill_top.to_html(false))


func _check_hover() -> void:
	print("[自测] 悬停")
	var tile: NeonTile = null
	for c: Control in s.grid_tiles():
		if c is NeonTile:
			tile = c
			break
	var rest: Vector2 = tile.body().global_position
	var glow: CanvasItem = tile.get_node("%Glow")
	await _hover(tile.get_global_rect().get_center())
	# 光 0.14 秒内亮满，0.25 秒第一拍闪一下再往下落：每帧都看，取最亮的那一下（只看某一刻会撞上回落）
	var brightest: float = 0.0
	var still: bool = true
	var frames: int = 0
	var start: int = Time.get_ticks_msec()
	var timer: SceneTreeTimer = get_tree().create_timer(0.3)
	while timer.time_left > 0.0:
		await get_tree().process_frame
		frames += 1
		brightest = maxf(brightest, glow.modulate.a)
		still = still and tile.body().global_position.is_equal_approx(rest)
	ok(tile.hovered() and brightest > 0.95 and still,
		"鼠标停在格子里的卡片上：光亮起来（最亮 %.2f），卡片不动（不抬起来）；0.3 秒 %d 帧、真实时间 %d 毫秒"
		% [brightest, frames, Time.get_ticks_msec() - start])
	await _hover(Vector2(960, 1075))
	await _wait(0.25)
	ok(not tile.hovered() and (tile.get_node("%Glow") as CanvasItem).modulate.a < 0.7, "移开：光淡回去")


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


func _sb(type_name: StringName, item: StringName = &"panel") -> NeonStyleBox:
	return s.theme.get_stylebox(item, type_name) as NeonStyleBox


func _check_knobs() -> void:
	print("[自测] 旋钮")
	var board: NeonStyleBox = _sb(&"NeonBoard")
	var live: NeonStyleBox = _sb(&"LiveButton", &"normal")
	var tile: NeonTile = s.clip_tiles()[0]
	var glow_full: float = board.glow_strength
	var radius: int = board.corner_radius_top_left
	s.set_glow(0.0)
	ok(is_zero_approx(board.glow_strength) and is_zero_approx(live.glow_strength) and is_zero_approx(tile.glow_box().glow_strength),
		"发光关：Tracklist 外框、LIVE、卡片都不发光")
	s.set_glow(0.5)
	ok(is_equal_approx(board.glow_strength, glow_full * 0.5) and is_equal_approx(tile.glow_box().glow_strength, 0.5), "发光弱：一半")
	s.set_glow(1.0)
	ok(is_equal_approx(board.glow_strength, glow_full) and is_equal_approx(tile.glow_box().glow_strength, 1.0), "发光强：回到主题里的值")
	s.set_tile(NeonLook.Tile.GRADIENT)
	ok(tile.shape_box().fill_bottom.get_luminance() < tile.shape_box().fill_top.get_luminance(), "Clip 卡片渐变：底下比上面深")
	await _check_layout("渐变")
	s.set_tile(NeonLook.Tile.DARK)
	ok(tile.shape_box().fill_top.get_luminance() < 0.2 and (tile.get_node("%Name") as Label).self_modulate.is_equal_approx(Color.WHITE),
		"Clip 卡片深色：深色的底、白字")
	await _check_layout("深色")
	s.set_tile(NeonLook.Tile.FLAT)
	ok(tile.shape_box().fill_top.is_equal_approx(tile.shape_box().fill_bottom), "Clip 卡片平涂：回来，上下一个颜色")
	var grid_slot: NeonSlot = null
	var technic_slot: NeonSlot = null
	for node: Node in s.get_tree().get_nodes_in_group(&"neon_slot"):
		if (node as NeonSlot).record:
			technic_slot = node
		else:
			grid_slot = node
	s.set_corner(NeonLook.PanelCorner.ROUND)
	ok(board.corner_style == NeonStyleBox.CornerStyle.ROUND and board.corner_radius_top_left == radius, "面板圆角：外框变圆角")
	await _check_layout("面板圆角")
	s.set_corner(NeonLook.PanelCorner.SQUARE)
	ok(board.corner_radius_top_left == 0 and live.corner_radius_top_left == 0, "面板直角：外框、LIVE 没有角")
	ok(technic_slot.corner == NeonLook.PanelCorner.ROUND and _sb(&"Technic").corner_style == NeonStyleBox.CornerStyle.ROUND,
		"面板直角：Technic 的长条和空位还是圆角")
	ok(tile.shape_box().corner_style == NeonStyleBox.CornerStyle.ROUND and tile.shape_box().corner_radius_top_left >= 8
		and grid_slot.corner == NeonLook.PanelCorner.ROUND, "面板怎么切，Clip 卡片和 Tracklist 的空格都还是圆角")
	await _check_layout("面板直角")
	s.set_corner(NeonLook.PanelCorner.CHAMFER)
	ok(board.corner_style == NeonStyleBox.CornerStyle.CHAMFER and board.corner_radius_top_left == radius, "面板切角：回到主题里的值")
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
	ok((panel.get_node("%GlowHigh") as Button).button_pressed and (panel.get_node("%BgGrid") as Button).button_pressed
		and (panel.get_node("%TileFlat") as Button).button_pressed, "按下的按钮对上现在的样子")
	_press(panel.get_node("%GlowOff"))
	await _frames(2)
	ok(is_zero_approx(look.glow) and (panel.get_node("%GlowOff") as Button).button_pressed, "按“发光 关”：生效")
	_press(panel.get_node("%CornerRound"))
	await _frames(2)
	ok(look.corner == NeonLook.PanelCorner.ROUND, "按“圆角”：生效")
	_press(panel.get_node("%TileDark"))
	await _frames(2)
	ok(look.tile == NeonLook.Tile.DARK and (panel.get_node("%TileDark") as Button).button_pressed, "按“深色”：生效")
	_press(panel.get_node("%GlowHigh"))
	_press(panel.get_node("%CornerCut"))
	_press(panel.get_node("%TileFlat"))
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
