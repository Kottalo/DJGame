extends "res://debug/checks/check_base.gd"
## 编排画面的无窗口自测：Godot --headless --path . res://screens/studio.tscn -- --check
## 查：
## - 画面里的东西都在 1920×1080 里、字放得下（空的、摆满、演奏完、结果面板、调试面板、tooltip）；
## - 格子、段落、每小节的结算格、左边的轨道头、小节尺对齐；
## - 拖卡片放上轨道（落点框、拖着走的那张藏起来）、放不下、拖到最后往回靠、挪、右键拿掉、拖回唱片箱拿掉；
## - 一场只能放一次 / 随便放几次（调试面板切）、试听；
## - 会变的字（小节数、分数、还差多少、唱片箱计数、轨道头、要求的记号）宽度不跟着字变、不推动旁边的东西；
## - 演奏（×8 速度）：每小节的格子、组合表、段落、总分和 Scorer 算的对得上；停止；结果面板的两个按钮；空格；
## - Ctrl+D 调试面板开关、暂停、按钮；轨道上的 Clip 停住出 tooltip（它的卡片）。

const BAR_W := StudioGrid.BAR_W
const TRACK_H := StudioGrid.TRACK_H
const TOP := "Margin/Rows/TopBar/Row/"

var s: Control
var arr: Arrangement
var level: LevelData
var grid: StudioGrid
var g: Rect2
## 演奏时每小节结算那一刻记下来的：[格子里写的分, 写的组合, 组合表里那一行亮没亮]
var _seen_bars: Dictionary = {}
var _seen_sections: Dictionary = {}


func run(scene: Node) -> void:
	s = scene as Control
	arr = s.arrangement
	level = s.level
	grid = s.grid_view()
	await _frames(4)
	g = grid.get_global_rect()
	print("[自测] 编排画面：格子 %s，唱片箱 %d 张，组合 %d 个" % [U.rect(grid), s.cards().size(), Game.combos.size()])
	await _check_layout("空的时候")
	_check_alignment()
	await _check_drag()
	await _check_reuse()
	await _check_listen()
	await _check_fixed_labels()
	await _check_play()
	await _check_debug_panel()
	await _check_tooltip()
	Game.set_speed(1.0)
	summary("编排画面")


func _bar_point(track: int, bar: int) -> Vector2:
	return g.position + Vector2((bar + 0.5) * BAR_W, (track + 0.5) * TRACK_H)


func _desc(p: Placement) -> String:
	return "没有" if p == null else "%s 第 %d 轨 第 %d 小节起" % [p.clip.title, p.track + 1, p.start + 1]


func _check_layout(when: String) -> void:
	await _frames(2)
	var off: String = U.off_screen(s)
	ok(off == "没有", "%s：东西都在屏幕里（超出的：%s）" % [when, off])
	var over: String = U.overflow(s)
	ok(over == "没有", "%s：字都放得下（放不下的：%s）" % [when, over])


func _check_alignment() -> void:
	ok(is_equal_approx(g.size.x, level.bars * BAR_W) and is_equal_approx(g.size.y, level.tracks * TRACK_H),
		"格子 %s = %d 小节 × %d 轨" % [U.rect(grid), level.bars, level.tracks])
	var worst: float = 0.0
	for b: int in level.bars:
		var c: Rect2 = s.cell_at(b).get_global_rect()
		worst = maxf(worst, maxf(absf(c.position.x - (g.position.x + b * BAR_W + 2.0)), absf(c.end.x - (g.position.x + (b + 1) * BAR_W - 2.0))))
	ok(worst < 0.6, "每小节的结算格对齐它那一小节（最多差 %.1f 像素）" % worst)
	worst = 0.0
	for i: int in level.sections.size():
		var sec: SectionData = level.sections[i]
		var r: Rect2 = s.section_head(i).get_global_rect()
		worst = maxf(worst, maxf(absf(r.position.x - (g.position.x + sec.start * BAR_W + 2.0)), absf(r.end.x - (g.position.x + sec.end() * BAR_W - 2.0))))
	ok(worst < 0.6, "段落对齐它那几小节（最多差 %.1f 像素）" % worst)
	worst = 0.0
	for i: int in level.tracks:
		var r: Rect2 = s.track_head(i).get_global_rect()
		worst = maxf(worst, maxf(absf(r.position.y - (g.position.y + i * TRACK_H)), absf(r.end.y - (g.position.y + (i + 1) * TRACK_H))))
	ok(worst < 0.6, "轨道头对齐它那一轨（最多差 %.1f 像素）" % worst)
	var ruler: Control = s.get_node("%Ruler")
	ok(absf(ruler.get_global_rect().position.x - g.position.x) < 0.6 and absf(ruler.get_global_rect().end.y - g.position.y) < 0.6,
		"小节尺在格子正上方 %s" % U.rect(ruler))


func _check_drag() -> void:
	print("[自测] 拖放")
	var card0: ClipCard = s.card_at(0)
	var card1: ClipCard = s.card_at(1)
	# 拖到半路：落点框、拖着走的那张
	await _drag_hold(card0.get_global_rect().get_center(), _bar_point(0, 0))
	var data: Variant = get_viewport().gui_get_drag_data()
	ok(data is Dictionary and data.get("kind") == &"card", "从唱片箱拖第 1 张卡：拖起来了")
	ok(grid.ghost_shown() and grid.ghost_ok(), "拖到第 1 轨第 1 小节上：落点框是绿的")
	var preview: Variant = data.get("preview") if data is Dictionary else null
	ok(is_instance_valid(preview) and not (preview as Control).visible, "拖到格子上：跟着鼠标的那张藏起来，换成落点框")
	await _release(_bar_point(0, 0))
	var p: Placement = arr.at(0, 0)
	ok(p != null and p.clip.id == &"four_floor" and p.start == 0 and p.track == 0, "松开：放上了（%s）" % _desc(p))
	ok(not grid.ghost_shown(), "松开以后落点框收起")
	ok(card0.used and (card0.get_node("%Mask") as Control).visible, "一场只能放一次：放上去的卡盖上“已放上轨道”")
	var view: ClipBlock = grid.view_of(p)
	var want: Rect2 = StudioGrid.slot_rect(0, 0, 4)
	await _wait(0.3)
	ok(view != null and view.position.is_equal_approx(want.position) and view.size.is_equal_approx(want.size),
		"轨道上的 Clip 摆在第 1–4 小节（%s）" % (U.rect(view) if view else "-"))
	ok(s.section_head(0).get_node("%Free").visible, "前奏没有要求：写着“没有要求”")
	# 放过的卡再拖
	var n: int = arr.placements.size()
	await _drag(card0.get_global_rect().get_center(), _bar_point(1, 4))
	ok(arr.placements.size() == n, "放过的卡再拖：拖不动")
	ok(s.toast_plate().visible and s.toast_plate().text().contains("一场只能放一次"), "提示“%s”" % s.toast_plate().text())
	# 放不下
	await _drag_hold(card1.get_global_rect().get_center(), _bar_point(0, 2))
	ok(grid.ghost_shown() and not grid.ghost_ok(), "拖到和四踩鼓重叠的地方：落点框是红的")
	await _release(_bar_point(0, 2))
	ok(arr.placements.size() == n, "松开：放不下，没放")
	# 拖到最后往回靠
	await _drag(card1.get_global_rect().get_center(), _bar_point(1, 15))
	var p1: Placement = arr.at(1, 15)
	ok(p1 != null and p1.clip.bars == 2 and p1.start == 14, "2 小节的拖到最后一小节：往回靠，从第 15 小节起（%s）" % _desc(p1))
	# 挪：在四踩鼓的第 2 小节上拿起，放到第 3 轨第 6 小节上 → 从第 5 小节起
	await _wait(0.3)
	var grab_at: Vector2 = view.get_global_rect().position + Vector2(BAR_W * 1.5, 30.0)
	await _drag(grab_at, _bar_point(2, 5))
	ok(p.track == 2 and p.start == 4, "拖着挪（在第 2 小节拿起，放到第 6 小节上）：从第 5 小节起（%s）" % _desc(p))
	await _wait(0.3)
	ok(view.position.is_equal_approx(StudioGrid.slot_rect(2, 4, 4).position) and is_equal_approx(view.modulate.a, 1.0),
		"挪完：Clip 滑到新的位置，不再是淡的（%s）" % U.rect(view))
	# 右键拿掉
	await _right_click_at(view.get_global_rect().get_center())
	ok(not arr.placements.has(p) and not card0.used, "右键拿掉：轨道上没了，卡片又能用")
	# 拖回唱片箱拿掉
	var crate: Control = s.get_node("%Crate")
	var v1: ClipBlock = grid.view_of(p1)
	await _drag_hold(v1.get_global_rect().get_center(), crate.get_global_rect().get_center())
	ok(crate.hint_shown(), "轨道上的 Clip 拖到唱片箱上：盖上“放到这里：从轨道上拿掉”")
	await _release(crate.get_global_rect().get_center())
	ok(not arr.placements.has(p1) and arr.is_empty(), "松开：拿掉了，轨道空了")
	ok(not crate.hint_shown(), "松开以后那一层收起")
	await _wait(0.4)


func _check_reuse() -> void:
	print("[自测] 一场只能放一次 ⇄ 随便放几次")
	var card2: ClipCard = s.card_at(2)
	Game.set_one_use(false)
	await _drag(card2.get_global_rect().get_center(), _bar_point(0, 0))
	await _drag(card2.get_global_rect().get_center(), _bar_point(1, 0))
	ok(arr.card_uses(2) == 2 and not card2.used, "随便放几次：同一张放了两次，卡片不盖")
	ok((s.get_node("%CrateCount") as Label).text == "轨道上 2 个 Clip", "唱片箱计数写“%s”" % (s.get_node("%CrateCount") as Label).text)
	Game.set_one_use(true)
	await _frames(2)
	ok(arr.card_uses(2) == 1 and card2.used, "改回一场只能放一次：多放的拿掉，只留一个，卡片盖上")
	s.clear_tracks()
	await _wait(0.3)


func _check_listen() -> void:
	print("[自测] 试听")
	var card3: ClipCard = s.card_at(3)
	_click_at(card3.get_global_rect().get_center())
	await _frames(2)
	ok(s.listening() == card3 and (card3.get_node("%Listen") as Control).visible, "点一下卡片：试听，色条上写“试听中”")
	var preview: AudioStreamPlayer = s.get_node("%Preview")
	ok(preview.stream == card3.clip.audio, "放的是这张卡的声音")
	_click_at(card3.get_global_rect().get_center())
	await _frames(2)
	ok(s.listening() == null and not (card3.get_node("%Listen") as Control).visible, "再点一下：停")


## 会变的字：换几种字，量它自己和旁边的东西有没有动。
func _check_fixed_labels() -> void:
	print("[自测] 会变的字不推动旁边")
	var bar_now: Label = s.get_node("%BarNow")
	await _same_layout(bar_now, ["– / 16", "1 / 16", "16 / 16", "8 / 16"], [s.get_node("%Play"), s.get_node(TOP + "ScoreBox"), s.get_node(TOP + "Info")])
	var score: Label = s.get_node("%Score")
	await _same_layout(score, ["0", "7", "1234", "−56"], [s.get_node(TOP + "ScoreBox/MeterCol"), s.get_node("%Play")])
	var verdict: Label = s.get_node("%Verdict")
	await _same_layout(verdict, ["", "还差 250", "达标！", "还差 7"], [s.get_node("%Target"), s.get_node("%Meter")])
	var count: Label = s.get_node("%CrateCount")
	await _same_layout(count, ["已放上 0 / 14", "已放上 14 / 14", "轨道上 23 个 Clip"], [s.get_node("Margin/Rows/Bottom/Crate/Col/Head/CrateHint")])
	var sub: Label = s.track_head(0).get_node("%Sub")
	await _same_layout(sub, ["空", "3 个 Clip", "十六分琶音", "—"], [s.track_head(0).get_node("%Name")])
	var play: Button = s.get_node("%Play")
	await _same_layout(play, ["▶  演奏", "■  停止"], [s.get_node(TOP + "Transport/Counter")])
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
		# settle 会弹一下（缩放），等弹完再量
		await _wait(0.35)
		if not need_text.get_global_rect().is_equal_approx(before):
			moved.append(["✓", "!", "✗"][state])
	head.reset(false)
	ok(moved.is_empty(), "段落要求的记号 ✓ / ! / ✗ 换来换去，后面的字不动（动了的：%s）" % ("没有" if moved.is_empty() else "、".join(moved)))
	(s.get_node("%Score") as Label).text = "0"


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


func _check_play() -> void:
	print("[自测] 演奏")
	# 空的时候按空格：演奏不了
	_key(KEY_SPACE)
	await _frames(2)
	ok(s.mode == 0 and s.toast_plate().text().contains("先从唱片箱"), "轨道是空的按空格：不演奏，提示“%s”" % s.toast_plate().text())
	s.demo()
	await _wait(0.4)
	ok(arr.placements.size() == 14, "摆一套示例编排：14 个 Clip 都放上了")
	ok(s.section_head(1).get_node("%Mark").text == "✓" and s.section_head(2).get_node("%Mark").text == "✓", "示例编排两段要求都达成（编排时就是 ✓）")
	await _check_layout("摆满了的时候")
	Game.set_speed(8.0)
	var clock: GigClock = s.gig_clock()
	clock.bar_done.connect(_on_bar_done)
	clock.section_done.connect(_on_section_done)
	_key(KEY_SPACE)
	await _frames(2)
	ok(s.mode == 1 and clock.running, "按空格：开始演奏")
	ok((s.get_node("%Play") as Button).text == "■  停止", "演奏按钮变成“■ 停止”")
	ok(grid.locked and s.card_at(5).locked, "演奏时轨道和唱片箱锁住")
	var finished: bool = await _until(func() -> bool: return s.mode == 2, 30.0)
	ok(finished, "放完出结果")
	# 结果面板：先淡入弹出 0.3 秒，再滚总分 0.8 秒
	await _wait(1.5)
	var result: Scorer.Result = s.last_result
	var bad: PackedStringArray = []
	for r: Scorer.BarResult in result.bars:
		var seen: Array = _seen_bars.get(r.bar, [])
		var want_combo: String = BarCell.combo_names(r.combo, r.genre_combo)
		if seen.is_empty():
			bad.append("第 %d 小节没结算" % (r.bar + 1))
			continue
		if seen[0] != "+%d" % r.score or seen[1] != want_combo:
			bad.append("第 %d 小节 格子「%s %s」≠ 算的「+%d %s」" % [r.bar + 1, seen[0], seen[1], r.score, want_combo])
		if r.combo and not seen[2]:
			bad.append("第 %d 小节 组合表的「%s」没亮" % [r.bar + 1, r.combo.title])
	ok(bad.is_empty(), "16 小节一小节一小节结算：格子里的分、组合和 Scorer 算的一样，组合表跟着亮%s" % ("" if bad.is_empty() else "（" + "，".join(bad) + "）"))
	bad.clear()
	for i: int in result.sections.size():
		var sr: Scorer.SectionResult = result.sections[i]
		if not sr.section.has_need():
			continue
		var want: StringName = &"SectionHeadOk" if sr.met else &"SectionHeadFail"
		if s.section_head(i).theme_type_variation != want or not _seen_sections.has(i):
			bad.append("%s %s" % [sr.section.title(), s.section_head(i).theme_type_variation])
	ok(bad.is_empty(), "有要求的段落放完变绿 / 变红%s" % ("" if bad.is_empty() else "（" + "，".join(bad) + "）"))
	ok(s.banked == result.total, "画面上累计的分 %d = Scorer 的总分 %d" % [s.banked, result.total])
	ok((s.get_node("%Score") as Label).text == str(result.total), "上面的分数滚到 %s" % (s.get_node("%Score") as Label).text)
	var panel: ResultPanel = s.result_panel()
	ok(panel.visible and panel.total_text() == str(result.total), "结果面板：总分 %s（%s）" % [panel.total_text(), (panel.get_node("%Title") as Label).text])
	ok((panel.get_node("%Title") as Label).text == ("过关！" if result.total >= level.target else "没到目标分"), "结果面板的标题对得上目标分 %d" % level.target)
	await _check_layout("结果面板")
	# 回去改编排：编排留着
	_press(panel.get_node("%Back"))
	await _frames(3)
	ok(s.mode == 0 and not panel.visible and arr.placements.size() == 14, "按“回去改编排”：回到编排，Clip 都还在")
	ok((s.get_node("%Play") as Button).text == "▶  演奏" and not grid.locked and s.cell_at(8).score_text() == "", "按钮、锁、每小节的格子都复原")
	# 演奏到一半停
	_press(s.get_node("%Play"))
	await _until(func() -> bool: return clock.bar_position() >= 3.0, 10.0)
	_press(s.get_node("%Play"))
	await _frames(3)
	ok(s.mode == 0 and not clock.running and not (s.get_node("%Playhead") as Control).visible, "演奏到第 4 小节按“停止”：回到编排，播放头收起")
	# 清空重来
	s.play()
	await _until(func() -> bool: return s.mode == 2, 30.0)
	await _wait(1.0)
	_press(panel.get_node("%Fresh"))
	await _frames(3)
	ok(s.mode == 0 and arr.is_empty(), "按“清空重来”：回到编排，轨道空了")
	clock.bar_done.disconnect(_on_bar_done)
	clock.section_done.disconnect(_on_section_done)
	Game.set_speed(1.0)
	await _wait(0.3)


func _on_bar_done(r: Scorer.BarResult) -> void:
	var cell: BarCell = s.cell_at(r.bar)
	var row: ComboRow = s.combo_row(r.combo.id) if r.combo else null
	_seen_bars[r.bar] = [cell.score_text(), cell.combo_text(), row != null and row.lit()]


func _on_section_done(sr: Scorer.SectionResult) -> void:
	_seen_sections[level.sections.find(sr.section)] = true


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
	_press(panel.get_node("%Target300"))
	await _frames(2)
	ok(level.target == 300 and (s.get_node("%Target") as Label).text == "目标 300", "按目标分 300：画面上写“目标 300”")
	_press(panel.get_node("%Target250"))
	_press(panel.get_node("%PreviewOn"))
	await _frames(2)
	ok(Game.preview_combos, "按“显示”：编排时显示组合")
	_press(panel.get_node("%Speed4"))
	await _frames(2)
	ok(is_equal_approx(Game.speed, 4.0) and overlay.speed_text() == "速度 ×4", "按 ×4：速度 ×4，右下角写“%s”" % overlay.speed_text())
	_press(panel.get_node("%Speed1"))
	await _frames(2)
	_press(panel.get_node("%Demo"))
	await _wait(0.4)
	ok(not overlay.is_open() and not get_tree().paused and arr.placements.size() == 14, "按“摆一套示例编排”：面板关上，摆好了")
	var cell: BarCell = s.cell_at(8)
	var found: Array[ComboData] = Scorer.combos_at(arr.playing_at(8), Game.combos)
	var want: String = BarCell.combo_names(found[0], found[1])
	ok(want != "" and cell.combo_text() == want, "编排时显示组合：第 9 小节的格子写着“%s”（算的“%s”）" % [cell.combo_text(), want])
	await _check_layout("编排时显示组合")
	_key(KEY_D, true)
	await _wait(0.3)
	ok(overlay.is_open(), "再按 Ctrl+D：打开")
	_press(panel.get_node("%PreviewOff"))
	_key(KEY_D, true)
	await _wait(0.3)
	ok(not overlay.is_open() and not get_tree().paused, "再按 Ctrl+D：关上，不暂停")
	ok(s.cell_at(8).combo_text() == "", "不显示组合：格子空着")


func _check_layout_of(root: Control, what: String) -> void:
	await _frames(2)
	var off: String = U.off_screen(root)
	ok(off == "没有", "%s：在屏幕里（超出的：%s）" % [what, off])
	var over: String = U.overflow(root)
	ok(over == "没有", "%s：字都放得下（放不下的：%s）" % [what, over])


func _check_tooltip() -> void:
	print("[自测] tooltip")
	var tip: Node = null
	for child: Node in Game.get_children():
		if child.has_method("shown_text"):
			tip = child
	var p: Placement = arr.at(2, 6)
	var view: ClipBlock = grid.view_of(p) if p else null
	ok(view != null, "第 3 轨第 7 小节上有 Clip（%s）" % _desc(p))
	if view == null or tip == null:
		return
	_move(view.get_global_rect().get_center() + Vector2(0, 8))
	await _frames(2)
	_move(view.get_global_rect().get_center() + Vector2(2, 8))
	await get_tree().create_timer(0.8, true, false, true).timeout
	var frame: Control = tip.frame()
	var card: ClipCard = null
	for child: Node in frame.get_children():
		if child is ClipCard:
			card = child
	ok(frame.visible and card != null and card.clip == p.clip, "鼠标停在轨道上的 Clip 上：tooltip 是它的卡片（%s）" % (card.clip.title if card else "-"))
	if card:
		await _check_layout_of(frame, "tooltip")
	_move(Vector2(960, 1060))
	await _frames(3)
	ok(not frame.visible, "鼠标移开：tooltip 收起")
