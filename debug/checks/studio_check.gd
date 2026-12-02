extends "res://debug/checks/check_base.gd"
## 编排画面（霓虹）的无窗口自测：Godot --headless --path . res://screens/studio.tscn -- --check
## 查：
## - 画面里的东西都在 1920×1080 里、字放得下（空的、摆满、演奏完、结果面板、调试面板、tooltip）；
## - 格子（4 轨 × 4 段，一格一张卡片，格子之间留缝）、空格子的虚线框、段头、段得分、左边的轨道头对齐；Technic 一排；
## - 拖放：卡片拖进空格子（绿框）、拖到有 Clip 的格子上（红框、不放、提示）、吸到鼠标下面那一格（缝里算近的那格）、
##   挪到空格子、拖到别的 Clip 上互换（金框）、右键拿掉、拖回 Clip 栏拿掉；
## - 拖着走的那张带惯性：甩的时候落在鼠标后面、往运动方向歪，停下来回正、追上；放下去从手上飞进格子，落定以后正好占满那一格；
## - 一场只能放一次 / 随便放几次、试听；
## - 会变的字（分数、通关分、钱币、Clip 栏计数、LIVE / STOP、段得分、要求的记号）不推动旁边的东西；
## - 编排时预览：每段的组合、规则和 Scorer 算的一样，会扣分的 Clip 套红框；
## - 演奏（×8 速度）好的示例、会扣分的示例：段得分（分、组合、算到的规则、颜色）、横幅、是 Technic 的那张牌亮、红框抖、
##   两段之间的缝、分数条（涨、扣、过线）、大分数的震屏和粒子，画面上进的分和 Scorer 的总分对得上；结果面板的明细；
##   停止、清空重来、空格；
## - Ctrl+D 调试面板：每个选项切过去生效；轨道上的 Clip、Clip 栏的卡片、Technic、段头停住出 tooltip。

const PITCH := StudioGrid.PITCH
const SLOT_W := StudioGrid.SLOT_W
const TRACK_H := StudioGrid.TRACK_H

var s: Control
var arr: Arrangement
var level: LevelData
var grid: StudioGrid
var meter: ScoreMeter
var g: Rect2
var _tip: Node


func run(scene: Node) -> void:
	s = scene as Control
	arr = s.arrangement
	level = s.level
	grid = s.grid_view()
	meter = s.score_meter()
	for child: Node in Game.get_children():
		if child.has_method("shown_text"):
			_tip = child
	await _frames(4)
	g = grid.get_global_rect()
	print("[自测] 编排画面：格子 %s，Clip 栏 %d 张，Technic %d 张，规则 %d 条" % [U.rect(grid), s.cards().size(), s.technic_ids().size(), Game.rules.size()])
	await _check_layout("空的时候")
	_check_alignment()
	await _check_drag()
	await _check_reuse()
	await _check_listen()
	await _check_fixed_labels()
	await _check_meter()
	await _check_preview()
	await _check_play_good()
	await _check_play_bad()
	await _check_stop_and_fresh()
	await _check_debug_panel()
	await _check_tooltip()
	await _check_clip_bar_feel()
	Game.set_speed(1.0)
	summary("编排画面")


## 第 track 轨、第 slot 段那一格的正中（画面坐标）。
func _cell_point(track: int, slot: int) -> Vector2:
	return g.position + StudioGrid.slot_rect(track, slot).get_center()


func _desc(p: Placement) -> String:
	return "没有" if p == null else "%s 第 %d 轨第 %d 段" % [p.clip.title, p.track + 1, p.slot + 1]


func _card_of(id: StringName) -> ClipCard:
	for c: ClipCard in s.cards():
		if c.clip.id == id:
			return c
	return null


## 让 Clip 栏滚到能看见这张卡片（卡片在横着滚的框里，可能在右边看不见的地方）。
func _show_card(card: ClipCard) -> void:
	var scroll: ScrollContainer = s.get_node("%Scroll")
	scroll.ensure_control_visible(card)
	await _frames(3)


func _check_layout(when: String) -> void:
	await _frames(2)
	var off: String = U.off_screen(s)
	ok(off == "没有", "%s：东西都在屏幕里（超出的：%s）" % [when, off])
	var over: String = U.overflow(s)
	ok(over == "没有", "%s：字都放得下（放不下的：%s）" % [when, over])


func _check_layout_of(root: Control, what: String) -> void:
	await _frames(2)
	var off: String = U.off_screen(root)
	ok(off == "没有", "%s：在屏幕里（超出的：%s）" % [what, off])
	var over: String = U.overflow(root)
	ok(over == "没有", "%s：字都放得下（放不下的：%s）" % [what, over])


func _check_alignment() -> void:
	ok(level.slots() == 4 and level.tracks == 4, "Tracklist 是 %d 轨 × %d 段" % [level.tracks, level.slots()])
	var want: Vector2 = StudioGrid.grid_size(level.slots(), level.tracks)
	ok(g.size.is_equal_approx(want), "格子 %s = %d 段 × %d 轨（一格 %d×%d，缝 %d×%d）" % [U.rect(grid), level.slots(), level.tracks,
		int(SLOT_W), int(TRACK_H), int(StudioGrid.GAP.x), int(StudioGrid.GAP.y)])
	var board: Rect2 = (s.get_node("%Board") as Control).get_global_rect()
	ok(board.encloses(g), "格子在 Tracklist 的面板里（面板 %s）" % U.rect(s.get_node("%Board")))
	var worst: float = 0.0
	for t: int in level.tracks:
		for i: int in level.slots():
			var r: Rect2 = grid.slot_view(t, i).get_global_rect()
			var cell: Rect2 = StudioGrid.slot_rect(t, i)
			worst = maxf(worst, (r.position - g.position - cell.position).length() + absf(r.size.x - cell.size.x) + absf(r.size.y - cell.size.y))
	ok(worst < 0.6, "空格子的虚线框正好占满每一格（最多差 %.1f 像素）" % worst)
	worst = 0.0
	for i: int in level.slots():
		var c: Rect2 = s.cell_at(i).get_global_rect()
		worst = maxf(worst, maxf(absf(c.position.x - (g.position.x + i * PITCH.x)), absf(c.end.x - (g.position.x + i * PITCH.x + SLOT_W))))
	ok(worst < 0.6, "每段的段得分对齐它那一列（最多差 %.1f 像素）" % worst)
	worst = 0.0
	for i: int in level.sections.size():
		var slot: int = floori(float(level.sections[i].start) / ClipData.BARS)
		var r: Rect2 = s.section_head(i).get_global_rect()
		worst = maxf(worst, maxf(absf(r.position.x - (g.position.x + slot * PITCH.x)), absf(r.end.x - (g.position.x + slot * PITCH.x + SLOT_W))))
	ok(worst < 0.6, "段头对齐它那一列（最多差 %.1f 像素）" % worst)
	worst = 0.0
	for i: int in level.tracks:
		var r: Rect2 = s.track_head(i).get_global_rect()
		worst = maxf(worst, maxf(absf(r.position.y - (g.position.y + i * PITCH.y)), absf(r.end.y - (g.position.y + i * PITCH.y + TRACK_H))))
	ok(worst < 0.6, "轨道头对齐它那一轨（最多差 %.1f 像素）" % worst)
	var ids: Array = s.technic_ids()
	var box: Container = s.get_node("%Technics")
	ok(box.get_child_count() == 5 and ids.size() == 3, "Technic 一排：%d 张示例 + %d 个空唱片位" % [ids.size(), box.get_child_count() - ids.size()])
	var detonate: NeonTechnic = s.technic(&"detonate")
	ok(detonate != null and detonate.has_art(), "“引爆”的唱片上有图（RuleData.art）")


func _check_drag() -> void:
	print("[自测] 拖放（吸到格子、互换）、拖着走的惯性、落地")
	var floor_card: ClipCard = _card_of(&"four_floor")
	var techno_card: ClipCard = _card_of(&"techno_drum")
	var amen_card: ClipCard = _card_of(&"amen_break")
	await _show_card(floor_card)
	# 拖起来，先停在格子左边，再往右甩进第 1 轨第 1 段
	var target: Vector2 = _cell_point(0, 0)
	var start: Vector2 = target - Vector2(300.0, 0.0)
	await _drag_hold(floor_card.get_global_rect().get_center(), start)
	var data: Variant = get_viewport().gui_get_drag_data()
	ok(data is Dictionary and data.get("kind") == &"card", "从 Clip 栏拖“四踩鼓”：拖起来了")
	var preview: DragPreview = data.get("preview") if data is Dictionary else null
	ok(is_instance_valid(preview) and preview.clip() == floor_card.clip, "拖着走的那张（DragPreview）是“四踩鼓”")
	await _wait(0.5)
	if is_instance_valid(preview):
		ok(absf(preview.tilt()) < 0.02 and preview.lag().length() < 2.0,
			"鼠标停着：那张追上鼠标、摆正（歪 %.3f，落后 %.1f 像素）" % [preview.tilt(), preview.lag().length()])
	for i: int in range(1, 11):
		_move(start.lerp(target, i / 10.0), MOUSE_BUTTON_MASK_LEFT)
		await _wait(0.016)
	if is_instance_valid(preview):
		ok(preview.tilt() > 0.05, "往右甩：卡片往右歪（%.2f 弧度）" % preview.tilt())
		ok(preview.lag().x > 20.0, "往右甩：卡片落在鼠标后面（%.0f 像素）" % preview.lag().x)
	ok(grid.ghost_shown() and grid.ghost_kind() == &"GhostOk", "甩到第 1 轨第 1 段的空格子上：落点框是绿的")
	ok(is_instance_valid(preview) and preview.visible, "拖到格子上：那张一直跟着鼠标")
	await _release(target)
	var p0: Placement = arr.at(0, 0)
	ok(p0 != null and p0.clip.id == &"four_floor", "松开：放上了（%s）" % _desc(p0))
	ok(not grid.ghost_shown(), "松开以后落点框收起")
	ok(floor_card.used and (floor_card.get_node("%Mask") as Control).visible, "一场只能放一次：放上去的卡盖上“已放上”")
	var v0: ClipBlock = grid.view_of(p0)
	var want: Rect2 = StudioGrid.slot_rect(0, 0)
	ok(v0 != null and (not is_zero_approx(v0.rotation) or not v0.position.is_equal_approx(want.position)),
		"刚松开：新的 Clip 从手上那张的地方、连着歪的角度飞进格子（歪 %.2f，在 %s）" % [v0.rotation if v0 else 0.0, str(v0.position) if v0 else "-"])
	await _wait(0.7)
	ok(v0 != null and v0.position.is_equal_approx(want.position) and v0.size.is_equal_approx(want.size) and is_zero_approx(v0.rotation)
		and v0.scale.is_equal_approx(Vector2.ONE), "落定：正好占满那一格、摆正、大小复原（%s）" % (U.rect(v0) if v0 else "-"))
	ok(not grid.slot_view(0, 0).visible and grid.slot_view(0, 1).visible, "放了 Clip 的格子不显示虚线框，空的显示")
	ok((v0.get_node("%Name") as Label).text == p0.clip.title, "卡片上写着名字「%s」" % (v0.get_node("%Name") as Label).text)
	# 放过的卡再拖
	var n: int = arr.placements.size()
	await _drag(floor_card.get_global_rect().get_center(), _cell_point(1, 1))
	ok(arr.placements.size() == n, "放过的卡再拖：拖不动")
	ok(s.toast_plate().visible and s.toast_plate().text().contains("一场只能放一次"), "提示“%s”" % s.toast_plate().text())
	# 拖到有 Clip 的格子上；鼠标停住以后那张回正
	await _show_card(techno_card)
	await _drag_hold(techno_card.get_global_rect().get_center(), _cell_point(0, 0))
	ok(grid.ghost_shown() and grid.ghost_kind() == &"GhostBad", "卡片拖到有 Clip 的格子上：落点框是红的")
	await _release(_cell_point(0, 0))
	ok(arr.placements.size() == n and arr.at(0, 0) == p0, "松开：没放，原来的还在")
	ok(s.toast_plate().text().contains("已经有 Clip"), "提示“%s”" % s.toast_plate().text())
	# 吸到鼠标下面那一格：第 2 段卡片的右边缘附近 → 第 2 段；第 3、4 段之间的缝里靠右 → 第 4 段
	var edge: Vector2 = g.position + Vector2(StudioGrid.slot_rect(1, 1).end.x - 6.0, StudioGrid.slot_rect(1, 1).get_center().y)
	await _drag(techno_card.get_global_rect().get_center(), edge)
	var p1: Placement = arr.at(1, 1)
	ok(p1 != null and p1.clip.id == &"techno_drum", "在第 2 段卡片的右边缘附近松开：吸进第 2 轨第 2 段（%s）" % _desc(p1))
	await _show_card(amen_card)
	var seam: Vector2 = g.position + Vector2(StudioGrid.seam_x(3) + 3.0, StudioGrid.slot_rect(2, 3).get_center().y)
	await _drag(amen_card.get_global_rect().get_center(), seam)
	var p2: Placement = arr.at(2, 3)
	ok(p2 != null and p2.clip.id == &"amen_break", "在第 3、4 段之间的缝里靠右松开：吸进第 3 轨第 4 段（%s）" % _desc(p2))
	# 挪到空格子
	await _wait(0.6)
	await _drag_hold(v0.get_global_rect().get_center() + Vector2(120.0, 10.0), _cell_point(3, 2))
	ok(grid.ghost_kind() == &"GhostOk", "轨道上的 Clip 拖到空格子上：落点框是绿的")
	ok(v0.modulate.a < 0.5, "拖着挪的时候原来那张淡下去")
	await _release(_cell_point(3, 2))
	ok(p0.track == 3 and p0.slot == 2 and arr.at(0, 0) == null, "松开：挪到第 4 轨第 3 段（%s）" % _desc(p0))
	await _wait(0.7)
	ok(v0.position.is_equal_approx(StudioGrid.slot_rect(3, 2).position) and is_equal_approx(v0.modulate.a, 1.0) and is_zero_approx(v0.rotation),
		"挪完：Clip 飞到新的格子，摆正，不再是淡的（%s）" % U.rect(v0))
	# 拖到别的 Clip 上：互换
	await _drag_hold(v0.get_global_rect().get_center(), _cell_point(1, 1))
	ok(grid.ghost_kind() == &"GhostSwap", "轨道上的 Clip 拖到别的 Clip 上：落点框是金的（互换）")
	await _release(_cell_point(1, 1))
	ok(p0.track == 1 and p0.slot == 1 and p1.track == 3 and p1.slot == 2, "松开：两个互换（%s ⇄ %s）" % [_desc(p0), _desc(p1)])
	await _wait(0.7)
	var v1: ClipBlock = grid.view_of(p1)
	ok(v0.position.is_equal_approx(StudioGrid.slot_rect(1, 1).position) and v1.position.is_equal_approx(StudioGrid.slot_rect(3, 2).position),
		"互换完：两个 Clip 都到了对方的格子")
	# 右键拿掉
	await _right_click_at(v0.get_global_rect().get_center())
	ok(not arr.placements.has(p0) and not floor_card.used, "右键拿掉：轨道上没了，卡片又能用")
	# 拖回 Clip 栏拿掉
	var crate: Control = s.get_node("%Crate")
	await _drag_hold(v1.get_global_rect().get_center(), crate.get_global_rect().get_center())
	ok(crate.hint_shown(), "轨道上的 Clip 拖到 Clip 栏上：盖上“放到这里：从轨道上拿掉”")
	await _release(crate.get_global_rect().get_center())
	ok(not arr.placements.has(p1), "松开：拿掉了")
	ok(not crate.hint_shown(), "松开以后那一层收起")
	s.clear_tracks()
	await _wait(0.4)
	ok(arr.is_empty(), "清空轨道")


func _check_reuse() -> void:
	print("[自测] 一场只能放一次 ⇄ 随便放几次")
	var card: ClipCard = _card_of(&"pluck")
	await _show_card(card)
	Game.set_one_use(false)
	await _drag(card.get_global_rect().get_center(), _cell_point(0, 0))
	await _drag(card.get_global_rect().get_center(), _cell_point(1, 0))
	ok(arr.card_uses(card.index) == 2 and not card.used, "随便放几次：同一张放了两次，卡片不盖")
	ok((s.get_node("%CrateCount") as Label).text == "轨道上 2 个 Clip", "Clip 栏计数写“%s”" % (s.get_node("%CrateCount") as Label).text)
	Game.set_one_use(true)
	await _frames(2)
	ok(arr.card_uses(card.index) == 1 and card.used, "改回一场只能放一次：多放的拿掉，只留一个，卡片盖上")
	s.clear_tracks()
	await _wait(0.3)


func _check_listen() -> void:
	print("[自测] 试听")
	var card: ClipCard = s.card_at(3)
	await _show_card(card)
	_click_at(card.get_global_rect().get_center())
	await _frames(2)
	ok(s.listening() == card and card.listening(), "点一下卡片：试听，右上角挂着“试听中”")
	var preview: AudioStreamPlayer = s.get_node("%Preview")
	ok(preview.stream == card.clip.audio, "放的是这张卡的声音")
	_click_at(card.get_global_rect().get_center())
	await _frames(2)
	ok(s.listening() == null and not card.listening(), "再点一下：停")


## 会变的字：换几种字，量它自己和旁边的东西有没有动。
func _check_fixed_labels() -> void:
	print("[自测] 会变的字不推动旁边")
	var number: Label = meter.get_node("%Number")
	await _same_layout(number, ["0", "7", "1234", "−56"], [meter.get_node("%Bar"), s.get_node("%Play")])
	await _same_layout(meter.get_node("%Target"), ["400", "1200", "90"], [meter.get_node("%Bar"), number])
	await _same_layout(s.get_node("%Coins"), ["0", "99", "12345"], [s.get_node("%Coin"), s.get_node("%Play")])
	meter.setup(level.target)
	var count: Label = s.get_node("%CrateCount")
	await _same_layout(count, ["已放上 0 / 15", "已放上 15 / 15", "轨道上 23 个 Clip"], [s.get_node("%CrateHint")])
	var play: Button = s.get_node("%Play")
	await _same_layout(play, ["LIVE!", "STOP"], [meter, s.get_node("%CoinPanel")])
	var cell: SegmentCell = s.cell_at(1)
	await _same_layout(cell.get_node("%Score"), [SegmentCell.EMPTY, "+12", "−130", "≈1234"], [cell.get_node("%Combo"), cell.get_node("%Mult"), cell.get_node("%Badge")])
	await _same_layout(cell.get_node("%Mult"), ["", "+50%", "+150% ×4", "×2"], [cell.get_node("%Combo"), cell.get_node("%Badge")])
	await _same_layout(cell.get_node("%Combo"), ["", "全编制", "全编制 · 纯正 · 很长很长的组合名字"], [cell.get_node("%Mult"), cell.get_node("%Badge")])
	cell.clear()
	var head: SectionHead = s.section_head(1)
	var need_text: Control = head.get_node("%NeedText")
	var before: Rect2 = need_text.get_global_rect()
	var moved: PackedStringArray = []
	for state: int in 3:
		if state == 0:
			head.set_met(true)
		elif state == 1:
			head.set_met(false)
		else:
			head.settle(false)
		await _wait(0.35)
		if not need_text.get_global_rect().is_equal_approx(before):
			moved.append("%s %s→%s（记号宽 %.0f）" % [["✓", "!", "✗"][state], str(before), str(need_text.get_global_rect()), (head.get_node("%Mark") as Control).size.x])
	head.reset(false)
	ok(moved.is_empty(), "段落要求的记号 ✓ / ! / ✗ 换来换去，后面的字不动（动了的：%s）" % ("没有" if moved.is_empty() else "、".join(moved)))


## 分数条：满格就是通关线（条上没有别的线）；差 1 分不满、不算过，到了才满、才过。
func _check_meter() -> void:
	print("[自测] 分数条：满了才通关")
	ok(not meter.has_node("%Notch") and meter.find_children("*", "Panel", true, false).all(
		func(p: Node) -> bool: return (p as Control).theme_type_variation != &"MeterMark"), "条上没有通关线的记号")
	var t: int = level.target
	meter.setup(t)
	meter.add(t - 1)
	await _wait(0.5)
	ok(not meter.passed and meter.fill_ratio() < 1.0 and meter.fill_ratio() > 0.95,
		"%d / %d 分：差 1 分，条没满（%.3f），不算过" % [t - 1, t, meter.fill_ratio()])
	meter.add(1)
	await _wait(0.5)
	ok(meter.passed and is_equal_approx(meter.fill_ratio(), 1.0), "%d / %d 分：条满了，算过" % [t, t])
	meter.add(t)
	await _wait(0.5)
	ok(meter.passed and is_equal_approx(meter.fill_ratio(), 1.0), "超过通关线：停在满格")
	meter.add(-t - 1)
	await _wait(0.9)
	ok(not meter.passed and meter.fill_ratio() < 1.0, "扣回通关线以下：不满，不算过（%.3f）" % meter.fill_ratio())
	meter.setup(t)
	await _frames(2)


## 给 label 换上每一种字：它自己的框、others 的框都不能动。
func _same_layout(label: Control, texts: Array, others: Array) -> void:
	var old_text: String = label.text
	var base: Array[Rect2] = []
	label.text = texts[0]
	await _frames(2)
	base.append(label.get_global_rect())
	for o: Control in others:
		base.append(o.get_global_rect())
	var bad: PackedStringArray = []
	for t: String in texts:
		label.text = t
		await _frames(2)
		if not label.get_global_rect().is_equal_approx(base[0]):
			bad.append("「%s」自己 %s" % [t, U.rect(label)])
		for i: int in others.size():
			if not (others[i] as Control).get_global_rect().is_equal_approx(base[i + 1]):
				bad.append("「%s」推动了 %s" % [t, (others[i] as Control).name])
	label.text = old_text
	await _frames(2)
	ok(bad.is_empty(), "%s 换字（%s）：大小不变、不推动旁边%s" % [label.name, " / ".join(texts), "" if bad.is_empty() else "（" + "，".join(bad) + "）"])


## 编排时预览：每段的组合、算到的规则（写在 tooltip）和 Scorer 算的（不算机率）一样，会扣分的 Clip 套红框。
func _check_preview() -> void:
	print("[自测] 编排时预览")
	Game.set_preview(true)
	s.demo_bad()
	await _wait(0.4)
	var r: Scorer.Result = Scorer.evaluate(level, arr.placements, Game.rulebook(), 0, false)
	var bad: PackedStringArray = []
	var warned_want: Array = []
	for seg: Scorer.SegmentResult in r.segments:
		var cell: SegmentCell = s.cell_at(seg.slot)
		var want: PackedStringArray = _expected_chips(seg)
		if cell.chip_texts() != want:
			bad.append("第 %d 段 %s ≠ %s" % [seg.slot + 1, cell.chip_texts(), want])
		if not seg.clips.is_empty() and cell.score_text() != "≈%d" % seg.total:
			bad.append("第 %d 段的分「%s」≠ ≈%d" % [seg.slot + 1, cell.score_text(), seg.total])
		if cell.combo_label() != SegmentCell.combo_text(seg):
			bad.append("第 %d 段的组合「%s」≠「%s」" % [seg.slot + 1, cell.combo_label(), SegmentCell.combo_text(seg)])
		for h: Scorer.RuleHit in seg.all_hits():
			if h.points < 0:
				for p: Placement in h.placements:
					if not warned_want.has(p):
						warned_want.append(p)
	ok(bad.is_empty(), "会扣分的示例：每段下面的分、组合、tooltip 里的规则和 Scorer 算的一样%s" % ("" if bad.is_empty() else "（" + "；".join(bad) + "）"))
	var wrong: PackedStringArray = []
	for p: Placement in arr.placements:
		if grid.view_of(p).warned() != warned_want.has(p):
			wrong.append(_desc(p))
	ok(not warned_want.is_empty() and wrong.is_empty(), "牵涉到扣分的 %d 个 Clip 套着红框，别的没有%s" % [warned_want.size(), "" if wrong.is_empty() else "（不对的：" + "、".join(wrong) + "）"])
	await _check_layout("预览会扣分的示例")
	s.demo_good()
	await _wait(0.4)
	var any_warn: bool = false
	for p: Placement in arr.placements:
		any_warn = any_warn or grid.view_of(p).warned()
	ok(not any_warn, "好的示例：没有红框")
	Game.set_preview(false)
	await _frames(2)
	var empty: bool = true
	for i: int in level.slots():
		empty = empty and s.cell_at(i).chip_texts().is_empty() and s.cell_at(i).score_text() == SegmentCell.EMPTY
	ok(empty, "关掉预览：每段下面空着")
	s.clear_tracks()
	await _wait(0.3)


## 一段演奏完 / 预览时记下的那几条：接的规则、叠和位置的规则、段落要求。
func _expected_chips(seg: Scorer.SegmentResult) -> PackedStringArray:
	var out: PackedStringArray = []
	for h: Scorer.RuleHit in seg.all_hits():
		out.append(SegmentCell.hit_text(h))
	if seg.section and seg.section.has_need():
		out.append(SegmentCell.need_text(seg))
	return out


## 演奏时每帧看着画面记下来的东西。
class Watch:
	var banners: Dictionary = {}
	var boundaries: Dictionary = {}
	var hurt: Array = []
	var coins: int = 0
	var bursts: int = 0
	var flash: float = 0.0
	var quaked: bool = false
	var drained: bool = false
	var passed_at: int = -1
	var lit_heads: int = 0
	var playhead_ok: bool = true


func _watch_play() -> Watch:
	var w := Watch.new()
	var layer: Control = s.get_node("%FloatLayer")
	var margin: Control = s.get_node("%Margin")
	var flash_rect: ColorRect = s.get_node("%Flash")
	var drain: Control = meter.get_node("%Drain")
	var clock: GigClock = s.gig_clock()
	var home: Vector2 = margin.position
	var start: int = Time.get_ticks_msec()
	while s.mode == 1 and Time.get_ticks_msec() - start < 40000:
		for child: Node in layer.get_children():
			if child is FloatPlate and (child as FloatPlate).theme_type_variation in [&"GoodBanner", &"BadBanner", &"ComboPlate"]:
				w.banners[(child as FloatPlate).text()] = true
			elif child is Coin:
				w.coins += 1
			elif child is Burst:
				w.bursts += 1
		var b: StringName = grid.boundary_shown()
		if b != &"":
			w.boundaries[b] = true
		for p: Placement in arr.placements:
			var v: ClipBlock = grid.view_of(p)
			if v and v.warned() and not w.hurt.has(p):
				w.hurt.append(p)
		for i: int in level.tracks:
			if s.track_head(i).lit() > 0.3:
				w.lit_heads += 1
		if clock.running and (s.get_node("%Playhead") as Control).visible:
			# 播放头走在卡片上，不停在两段之间的缝里
			var x: float = s.playhead_x()
			if x < -0.5 or x > grid.size.x + 0.5 or fposmod(x, PITCH.x) > SLOT_W + 0.5:
				w.playhead_ok = false
		w.flash = maxf(w.flash, flash_rect.color.a)
		w.quaked = w.quaked or not margin.position.is_equal_approx(home)
		w.drained = w.drained or drain.modulate.a > 0.5
		if w.passed_at < 0 and meter.passed:
			w.passed_at = s.banked
		await get_tree().process_frame
	return w


## 放完以后：每段的得分、分数条、累计的分都和 Scorer 算的一样。
func _check_after_play(result: Scorer.Result, w: Watch, what: String) -> void:
	var bad: PackedStringArray = []
	for seg: Scorer.SegmentResult in result.segments:
		var cell: SegmentCell = s.cell_at(seg.slot)
		var want_score: String = RuleData.points_text(seg.total) if seg.total != 0 else "0"
		if not seg.clips.is_empty() or seg.total != 0:
			if cell.score_text() != want_score:
				bad.append("第 %d 段的分「%s」≠ %s" % [seg.slot + 1, cell.score_text(), want_score])
		if cell.chip_texts() != _expected_chips(seg):
			bad.append("第 %d 段记下的 %s ≠ %s" % [seg.slot + 1, cell.chip_texts(), _expected_chips(seg)])
		if cell.combo_label() != SegmentCell.combo_text(seg):
			bad.append("第 %d 段的组合「%s」≠「%s」" % [seg.slot + 1, cell.combo_label(), SegmentCell.combo_text(seg)])
		var look: int = SegmentCell.State.GOOD if seg.total > 0 else (SegmentCell.State.BAD if seg.total < 0 else SegmentCell.State.IDLE)
		if cell.state != look:
			bad.append("第 %d 段的圆章是 %d，该是 %d" % [seg.slot + 1, cell.state, look])
	ok(bad.is_empty(), "%s：每段的段得分（分、组合、算到的规则、圆章的颜色）和 Scorer 算的一样%s" % [what, "" if bad.is_empty() else "（" + "；".join(bad) + "）"])
	ok(s.banked == result.total and meter.value == result.total, "%s：进了分数条的分 %d = 分数条 %d = Scorer 的总分 %d" % [what, s.banked, meter.value, result.total])
	var number: String = "%d" % result.total if result.total >= 0 else "−%d" % -result.total
	ok(meter.number_text() == number, "%s：分数条的数字滚到 %s" % [what, meter.number_text()])
	ok(meter.passed == (result.total >= level.target), "%s：%s通关线（%s）" % [what, "过了" if meter.passed else "没过", meter.status_text()])
	ok(is_equal_approx(meter.fill_ratio(), clampf(float(result.total) / level.target, 0.0, 1.0)) and (meter.fill_ratio() >= 1.0) == meter.passed,
		"%s：条填到 %.2f，%s" % [what, meter.fill_ratio(), "满了，过了" if meter.passed else "没满，没过"])
	# 横幅、是 Technic 的那张亮
	var missing: PackedStringArray = []
	var hit_ids: Dictionary = {}
	for seg: Scorer.SegmentResult in result.segments:
		for h: Scorer.RuleHit in seg.all_hits():
			hit_ids[h.rule.id] = true
			if not w.banners.has(SegmentCell.hit_text(h)):
				missing.append("横幅「%s」" % SegmentCell.hit_text(h))
	var technics: int = 0
	for id: StringName in hit_ids:
		var card: NeonTechnic = s.technic(id)
		if card:
			technics += 1
			if card.flashes() == 0:
				missing.append("Technic「%s」没亮" % id)
	ok(missing.is_empty(), "%s：算到的 %d 条规则都打了横幅，其中是 Technic 的 %d 张牌亮了%s" % [what, hit_ids.size(), technics, "" if missing.is_empty() else "（" + "，".join(missing) + "）"])
	ok(w.coins > 0, "%s：每小节的金币飞进分数条（看到 %d 次）" % [what, w.coins])
	ok(w.lit_heads > 0, "%s：轨道头的灯跟着拍子闪" % what)
	ok(w.playhead_ok, "%s：播放头一直走在正在放的那一段的卡片上（不停在缝里）" % what)


func _check_play_good() -> void:
	print("[自测] 演奏：好的示例")
	s.demo_good()
	await _wait(0.4)
	ok(arr.placements.size() == Demos.GOOD.size(), "好的示例：%d 个 Clip 都放上了" % Demos.GOOD.size())
	await _check_layout("摆满了的时候")
	for id: StringName in s.technic_ids():
		(s.technic(id) as NeonTechnic)._flashes = 0
	Game.set_speed(8.0)
	var clock: GigClock = s.gig_clock()
	_key(KEY_SPACE)
	await _frames(2)
	ok(s.mode == 1 and clock.running, "按空格：开始演奏")
	ok((s.get_node("%Play") as Button).text == "STOP", "LIVE! 按钮变成“STOP”")
	ok(grid.locked and s.card_at(5).locked, "演奏时轨道和 Clip 栏锁住")
	var w: Watch = await _watch_play()
	ok(s.mode == 2, "放完出结果")
	var result: Scorer.Result = s.last_result
	await _check_after_play(result, w, "好的示例")
	ok(result.rules(-1) == 0 and w.hurt.is_empty(), "好的示例：没有扣分，没有 Clip 抖红框")
	ok(w.boundaries.has(&"BoundaryGood") and not w.boundaries.has(&"BoundaryBad"), "两段之间接得好：那条缝亮绿的")
	ok(w.passed_at >= level.target, "演奏到 %d 分时过了通关线" % w.passed_at)
	var big: bool = false
	for seg: Scorer.SegmentResult in result.segments:
		big = big or seg.total >= 150
	ok(not big or (w.bursts > 0 and w.flash > 0.1 and w.quaked), "分很多的那一段：爆粒子、闪一下、画面震（粒子 %d 次、闪 %.2f、震 %s）" % [w.bursts, w.flash, w.quaked])
	# 结果面板：先淡入弹出 0.3 秒，再滚总分 0.8 秒
	await _wait(1.5)
	var panel: ResultPanel = s.result_panel()
	var total_text: String = "%d" % result.total if result.total >= 0 else "−%d" % -result.total
	ok(panel.visible and panel.total_text() == total_text, "结果面板：总分 %s（%s）" % [panel.total_text(), (panel.get_node("%Title") as Label).text])
	ok((panel.get_node("%Title") as Label).text == ("通关！" if result.total >= level.target else "没通关"), "结果面板的标题对得上通关线 %d" % level.target)
	var lines: Array = panel.line_texts()
	var want_lines: Array = [["音乐（Clip、组合、倍数）", ResultPanel.signed(result.music())], ["加分的规则", ResultPanel.signed(result.rules(1))], ["扣分的规则", ResultPanel.signed(result.rules(-1))]]
	ok(lines.size() >= 3 and lines.slice(0, 3) == want_lines, "结果面板的明细：%s" % str(lines))
	await _check_layout("结果面板")
	_press(panel.get_node("%Back"))
	await _frames(3)
	ok(s.mode == 0 and not panel.visible and arr.placements.size() == Demos.GOOD.size(), "按“回去改编排”：回到编排，Clip 都还在")
	ok((s.get_node("%Play") as Button).text == "LIVE!" and not grid.locked and s.cell_at(2).score_text() == SegmentCell.EMPTY, "按钮、锁、段得分都复原")
	ok(meter.value == 0 and meter.number_text() == "0" and not meter.passed, "分数条回到 0")
	Game.set_speed(1.0)


func _check_play_bad() -> void:
	print("[自测] 演奏：会扣分的示例")
	s.demo_bad()
	await _wait(0.4)
	Game.set_speed(8.0)
	s.play()
	var w: Watch = await _watch_play()
	var result: Scorer.Result = s.last_result
	await _check_after_play(result, w, "会扣分的示例")
	var want_hurt: Array = []
	for seg: Scorer.SegmentResult in result.segments:
		for h: Scorer.RuleHit in seg.all_hits():
			if h.points < 0:
				for p: Placement in h.placements:
					if not want_hurt.has(p):
						want_hurt.append(p)
	var not_hurt: PackedStringArray = []
	for p: Placement in want_hurt:
		if not w.hurt.has(p):
			not_hurt.append(_desc(p))
	ok(result.rules(-1) < 0 and not_hurt.is_empty(), "扣分的规则牵涉到的 %d 个 Clip 都套红框抖了一下%s" % [want_hurt.size(), "" if not_hurt.is_empty() else "（没抖的：" + "、".join(not_hurt) + "）"])
	ok(w.boundaries.has(&"BoundaryBad"), "两段之间接得不好：那条缝亮红的")
	ok(w.drained, "扣分时分数条红的一截亮一下再消掉")
	await _wait(1.5)
	var panel: ResultPanel = s.result_panel()
	ok(panel.visible and (panel.get_node("%Title") as Label).text == "没通关", "结果面板：没通关（%s）" % panel.total_text())
	var lines: Array = panel.line_texts()
	var need_lines: int = 0
	for seg: Scorer.SegmentResult in result.segments:
		if seg.section and seg.section.has_need():
			need_lines += 1
	ok(lines.size() == 3 + need_lines, "明细有音乐、加分、扣分和 %d 段要求（%s）" % [need_lines, str(lines)])
	await _check_layout("结果面板（没通关）")
	_key(KEY_SPACE)
	await _frames(3)
	ok(s.mode == 0 and not panel.visible, "结果面板上按空格：回到编排")
	Game.set_speed(1.0)


func _check_stop_and_fresh() -> void:
	print("[自测] 停止、清空重来")
	var clock: GigClock = s.gig_clock()
	Game.set_speed(8.0)
	_press(s.get_node("%Play"))
	await _until(func() -> bool: return clock.bar_position() >= 5.0, 10.0)
	_press(s.get_node("%Play"))
	await _frames(3)
	ok(s.mode == 0 and not clock.running and not (s.get_node("%Playhead") as Control).visible, "演奏到第 6 小节按“STOP”：回到编排，播放头收起")
	ok(s.staging_idle() and meter.value == 0, "停了：排着的结算不再放，分数条回到 0")
	await _wait(0.6)
	ok(meter.value == 0 and s.banked == 0, "停了以后飞着的金币也不再进分（%d）" % meter.value)
	s.play()
	await _until(func() -> bool: return s.mode == 2, 40.0)
	await _wait(1.0)
	_press(s.result_panel().get_node("%Fresh"))
	await _frames(3)
	ok(s.mode == 0 and arr.is_empty(), "按“清空重来”：回到编排，轨道空了")
	_key(KEY_SPACE)
	await _frames(2)
	ok(s.mode == 0 and s.toast_plate().text().contains("先从 Clip 栏"), "轨道是空的按空格：不演奏，提示“%s”" % s.toast_plate().text())
	Game.set_speed(1.0)
	await _wait(0.3)


func _check_debug_panel() -> void:
	print("[自测] 调试面板")
	var tools: Node = get_node("/root/DebugTools")
	var overlay: CanvasLayer = tools.overlay
	_key(KEY_D, true)
	await _wait(0.3)
	ok(overlay.is_open() and get_tree().paused, "Ctrl+D：打开调试面板，游戏暂停")
	var panel: Control = overlay.panel()
	await _check_layout_of(panel, "调试面板")
	_press(panel.get_node("%Reuse"))
	await _frames(2)
	ok(not Game.one_use and (panel.get_node("%Reuse") as Button).button_pressed, "按“随便放几次”：切过去，按钮按下")
	_press(panel.get_node("%OneUse"))
	await _frames(2)
	ok(Game.one_use, "按“一场只能放一次”：切回来")
	_press(panel.get_node("%DrumGenre"))
	await _frames(2)
	ok(Game.drum_by == &"genre", "鼓打架按“风格不同”")
	_press(panel.get_node("%DrumAny"))
	await _frames(2)
	ok(Game.drum_by == &"any", "鼓打架按“任何两个不同的鼓”")
	_press(panel.get_node("%DrumGroove"))
	_press(panel.get_node("%PenaltyHeavy"))
	await _frames(2)
	ok(is_equal_approx(Game.penalty_scale, 2.0), "扣分力度“重 ×2”")
	_press(panel.get_node("%PenaltyMid"))
	await _frames(2)
	ok(is_equal_approx(Game.penalty_scale, 1.0) and Game.drum_by == &"groove", "切回“中 ×1”、“节奏型不同”")
	_press(panel.get_node("%Target500"))
	await _frames(2)
	ok(level.target == 500 and (meter.get_node("%Target") as Label).text == "500", "按通关线 500：分数条右边写“%s”" % (meter.get_node("%Target") as Label).text)
	_press(panel.get_node("%Target400"))
	_press(panel.get_node("%PreviewOn"))
	await _frames(2)
	ok(Game.preview, "按“显示组合、规则、红框”：编排时预览")
	_press(panel.get_node("%Speed4"))
	await _frames(2)
	ok(is_equal_approx(Game.speed, 4.0) and overlay.speed_text() == "速度 ×4", "按 ×4：速度 ×4，右下角写“%s”" % overlay.speed_text())
	_press(panel.get_node("%Speed1"))
	await _frames(2)
	_press(panel.get_node("%DemoBad"))
	await _wait(0.4)
	ok(not overlay.is_open() and not get_tree().paused and arr.placements.size() == Demos.BAD.size(), "按“会扣分的示例”：面板关上，摆好了")
	var warned: int = 0
	for p: Placement in arr.placements:
		warned += 1 if grid.view_of(p).warned() else 0
	ok(warned > 0, "预览开着：会扣分的 %d 个 Clip 套着红框" % warned)
	_key(KEY_D, true)
	await _wait(0.3)
	_press(panel.get_node("%DemoGood"))
	await _wait(0.4)
	ok(not overlay.is_open() and arr.placements.size() == Demos.GOOD.size(), "按“好的示例（一路加分）”：面板关上，摆好了")
	await _check_layout("编排时预览好的示例")
	_key(KEY_D, true)
	await _wait(0.3)
	ok(overlay.is_open(), "再按 Ctrl+D：打开")
	_press(panel.get_node("%PreviewOff"))
	_key(KEY_D, true)
	await _wait(0.3)
	ok(not overlay.is_open() and not get_tree().paused, "再按 Ctrl+D：关上，不暂停")
	ok(s.cell_at(2).chip_texts().is_empty(), "不预览：每段下面空着")


func _check_tooltip() -> void:
	print("[自测] tooltip")
	if _tip == null:
		ok(false, "找不到 tooltip 层")
		return
	var frame: Control = _tip.frame()
	var p: Placement = arr.at(1, 2)
	var view: ClipBlock = grid.view_of(p) if p else null
	ok(view != null, "第 2 轨第 3 段上有 Clip（%s）" % _desc(p))
	if view:
		await _rest_on(view.get_global_rect().get_center() + Vector2(0, 8))
		var tip: NeonTechnicTip = _tip_content(frame)
		ok(frame.visible and tip != null and (tip.get_node("%TipName") as Label).text == p.clip.title,
			"鼠标停在轨道上的 Clip 上：贴在旁边的 tooltip 写着「%s」" % ((tip.get_node("%TipName") as Label).text if tip else "-"))
		if tip:
			_check_pointer(tip, view.get_global_rect(), "轨道上的 Clip")
		await _check_layout_of(frame, "Clip 的 tooltip")
	var card: ClipCard = s.card_at(0)
	await _show_card(card)
	await _rest_on(card.get_global_rect().get_center())
	ok(frame.visible and _tip.side() == TipLayer.Side.TOP, "鼠标停在 Clip 栏的卡片上：tooltip 贴在卡片上面")
	var ctip: NeonTechnicTip = _tip_content(frame)
	if ctip:
		_check_pointer(ctip, card.get_global_rect(), "Clip 栏的卡片")
	await _check_layout_of(frame, "Clip 栏卡片的 tooltip")
	var technic: NeonTechnic = s.technic(&"detonate")
	await _rest_on(technic.get_global_rect().get_center())
	var ttip: NeonTechnicTip = _tip_content(frame)
	ok(frame.visible and ttip != null and (ttip.get_node("%TipName") as Label).text == technic.title, "鼠标停在 Technic 上：tooltip 写着「%s」" % technic.title)
	if ttip:
		_check_pointer(ttip, technic.get_global_rect(), "Technic")
	await _check_layout_of(frame, "Technic 的 tooltip")
	var head: SectionHead = s.section_head(1)
	await _rest_on(head.get_global_rect().get_center())
	ok(frame.visible and _tip.shown_text().begins_with(head.section.title()), "鼠标停在段头上：tooltip「%s」" % _tip.shown_text().replace("\n", " / "))
	_move(Vector2(960, 1075))
	await _frames(3)
	ok(not frame.visible, "鼠标移开：tooltip 收起")


## tooltip 的箭头尖正好碰到牌（压进去不超过 2 像素、离开不超过 0.5 像素），框本身不盖住牌。
func _check_pointer(tip: NeonTechnicTip, anchor: Rect2, what: String) -> void:
	var body: Rect2 = (tip.get_node("%Body") as Control).get_global_rect()
	var reach: float = (tip.get_node("%Pointer") as Control).reach()
	var gap: float
	match _tip.side():
		TipLayer.Side.TOP:
			gap = anchor.position.y - (body.end.y + reach)
		TipLayer.Side.BOTTOM:
			gap = (body.position.y - reach) - anchor.end.y
		TipLayer.Side.RIGHT:
			gap = (body.position.x - reach) - anchor.end.x
		_:
			gap = anchor.position.x - (body.end.x + reach)
	ok(gap <= 0.5 and gap >= -2.0, "%s的 tooltip：箭头尖碰到牌（差 %.1f 像素）" % [what, gap])
	ok(not body.intersects(anchor), "%s的 tooltip：框不盖住牌" % what)


## Clip 栏：悬停不抬起来（扫光、跟着拍子弹），光不被滚动框裁掉，鼠标中键拖着滚（松手带惯性滑一段）。
func _check_clip_bar_feel() -> void:
	print("[自测] Clip 栏：悬停、光不被裁、中键拖着滚")
	var scroll: ScrollContainer = s.get_node("%Scroll")
	scroll.scroll_horizontal = 0
	await _frames(3)
	var card: ClipCard = s.card_at(1)
	var room: Rect2 = scroll.get_global_rect()
	var lit: Rect2 = card.get_global_rect().grow(card.glow_box().glow_size * 0.8)
	ok(room.position.y <= lit.position.y and room.end.y >= lit.end.y,
		"卡片上下的光在滚动框里，不被裁掉（框 %s，卡片带光 %s）" % [room, lit])
	var rest: Vector2 = card.body().global_position
	_move(card.get_global_rect().get_center())
	await _frames(2)
	await _wait(0.15)
	var sweep: float = card.sweep_at()
	ok(card.hovered() and sweep > -0.4 and sweep < 1.4, "停上去：一道斜光扫过去（扫到 %.2f）" % sweep)
	await _wait(1.0)
	ok(card.body().global_position.is_equal_approx(rest), "停上去：卡片不动、不抬起来")
	ok(card.hover_beats() >= 2, "停着：跟着 %d BPM 的拍子弹了 %d 下" % [LevelData.BPM, card.hover_beats()])
	_move(Vector2(960, 1075))
	await _wait(0.3)
	ok(not card.hovered() and (card.get_node("%Icon") as Control).scale.is_equal_approx(Vector2.ONE), "移开：停下，图标回到原来大小")
	# 中键拖着滚
	var drag: DragScroll = Game.get_node("DragScroll")
	var at: Vector2 = s.card_at(0).get_global_rect().get_center()
	_move(at)
	await _frames(2)
	_button(at, MOUSE_BUTTON_MIDDLE, true)
	ok(drag.dragging() == scroll, "中键按在 Clip 栏上：抓住 Clip 栏")
	for i: int in 6:
		at += Vector2(-50, 7)
		_move(at, MOUSE_BUTTON_MASK_MIDDLE)
		await _frames(1)
	ok(absi(scroll.scroll_horizontal - 300) <= 2, "往左拖 300（顺带往下 42）：内容跟着手横着走（滚到 %d）" % scroll.scroll_horizontal)
	_button(at, MOUSE_BUTTON_MIDDLE, false)
	ok(drag.dragging() == null and drag.coasting() == scroll, "松手：带着速度再滑一段")
	await _until(func() -> bool: return drag.coasting() == null, 4.0)
	ok(drag.coasting() == null and scroll.scroll_horizontal > 300, "滑一段停下来（停在 %d）" % scroll.scroll_horizontal)
	var stopped: int = scroll.scroll_horizontal
	_button(at, MOUSE_BUTTON_MIDDLE, true)
	_button(at, MOUSE_BUTTON_MIDDLE, false)
	await _frames(3)
	ok(scroll.scroll_horizontal == stopped, "中键点一下不拖：不动")
	var outside: Vector2 = s.get_node("%Board").get_global_rect().get_center()
	_move(outside)
	await _frames(2)
	_button(outside, MOUSE_BUTTON_MIDDLE, true)
	ok(drag.dragging() == null, "中键按在不能滚的地方：什么都不抓")
	_button(outside, MOUSE_BUTTON_MIDDLE, false)
	scroll.scroll_horizontal = 0
	await _frames(2)


func _tip_content(frame: Control) -> NeonTechnicTip:
	for child: Node in frame.get_children():
		if child is NeonTechnicTip and not child.is_queued_for_deletion():
			return child
	return null


## 鼠标挪到 at 停住，等 tooltip 出来（tooltip 按真实时间等）。
func _rest_on(at: Vector2) -> void:
	_move(at)
	await _frames(2)
	_move(at + Vector2(2, 0))
	await get_tree().create_timer(0.8, true, false, true).timeout
