extends "res://debug/checks/check_base.gd"
## 编排画面的无窗口自测：Godot --headless --path . res://screens/studio.tscn -- --check
## 查：
## - 画面里的东西都在 1920×1080 里、字放得下（空的、摆满、规则表三页、演奏完、结果面板、调试面板、tooltip）；
## - 格子（4 轨 × 4 段）、段落、每段的结算格、左边的轨道头、小节尺对齐；
## - 拖放：卡片拖进空格子（绿框）、拖到有 Clip 的格子上（红框、不放、提示）、吸到鼠标下面那一格、挪到空格子、
##   拖到别的 Clip 上互换（金框）、右键拿掉、拖回唱片箱拿掉；
## - 一场只能放一次 / 随便放几次、试听；
## - 会变的字（小节数、分数条的数字和状态、通关线的牌子、唱片箱计数、轨道头、结算格、要求的记号）不推动旁边的东西；
## - 规则表：三页分页、每条规则写成一句、扣分按力度写；
## - 编排时预览：每段的组合、规则和 Scorer 算的一样，会扣分的 Clip 套红框；
## - 演奏（×8 速度）好的示例、会扣分的示例：每段的格子（分、组合、规则的小牌子）、规则表和组合表亮、横幅、红框抖、
##   两段之间的线、分数条（涨、扣、过线）、大分数的震屏和粒子，画面上进的分和 Scorer 的总分对得上；结果面板的明细；
##   停止、清空重来、空格；
## - Ctrl+D 调试面板：每个选项切过去生效；轨道上的 Clip、规则表的一行停住出 tooltip。

const SLOT_W := StudioGrid.SLOT_W
const BAR_W := StudioGrid.BAR_W
const TRACK_H := StudioGrid.TRACK_H
const TOP := "Margin/Rows/TopBar/Row/"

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
	print("[自测] 编排画面：格子 %s，唱片箱 %d 张，组合 %d 个，规则 %d 条" % [U.rect(grid), s.cards().size(), Game.combos.size(), Game.rules.size()])
	await _check_layout("空的时候")
	_check_alignment()
	await _check_drag()
	await _check_reuse()
	await _check_listen()
	await _check_fixed_labels()
	await _check_rules_panel()
	await _check_preview()
	await _check_play_good()
	await _check_play_bad()
	await _check_stop_and_fresh()
	await _check_debug_panel()
	await _check_tooltip()
	Game.set_speed(1.0)
	summary("编排画面")


## 第 track 轨、第 slot 段那一格的正中（画面坐标）。
func _cell_point(track: int, slot: int) -> Vector2:
	return g.position + Vector2((slot + 0.5) * SLOT_W, (track + 0.5) * TRACK_H)


func _desc(p: Placement) -> String:
	return "没有" if p == null else "%s 第 %d 轨第 %d 段" % [p.clip.title, p.track + 1, p.slot + 1]


func _card_of(id: StringName) -> ClipCard:
	for c: ClipCard in s.cards():
		if c.clip.id == id:
			return c
	return null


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
	ok(is_equal_approx(g.size.x, level.slots() * SLOT_W) and is_equal_approx(g.size.y, level.tracks * TRACK_H),
		"格子 %s = %d 段 × %d 轨（一段 %d 像素）" % [U.rect(grid), level.slots(), level.tracks, int(SLOT_W)])
	var worst: float = 0.0
	for i: int in level.slots():
		var c: Rect2 = s.cell_at(i).get_global_rect()
		worst = maxf(worst, maxf(absf(c.position.x - (g.position.x + i * SLOT_W + 2.0)), absf(c.end.x - (g.position.x + (i + 1) * SLOT_W - 2.0))))
	ok(worst < 0.6, "每段的结算格对齐它那一列（最多差 %.1f 像素）" % worst)
	worst = 0.0
	for i: int in level.sections.size():
		var sec: SectionData = level.sections[i]
		var r: Rect2 = s.section_head(i).get_global_rect()
		worst = maxf(worst, maxf(absf(r.position.x - (g.position.x + sec.slot() * SLOT_W + 2.0)), absf(r.end.x - (g.position.x + (sec.slot() + 1) * SLOT_W - 2.0))))
	ok(worst < 0.6, "段落对齐它那一列（最多差 %.1f 像素）" % worst)
	worst = 0.0
	for i: int in level.tracks:
		var r: Rect2 = s.track_head(i).get_global_rect()
		worst = maxf(worst, maxf(absf(r.position.y - (g.position.y + i * TRACK_H)), absf(r.end.y - (g.position.y + (i + 1) * TRACK_H))))
	ok(worst < 0.6, "轨道头对齐它那一轨（最多差 %.1f 像素）" % worst)
	var ruler: Control = s.get_node("%Ruler")
	ok(absf(ruler.get_global_rect().position.x - g.position.x) < 0.6 and absf(ruler.get_global_rect().end.y - g.position.y) < 0.6,
		"小节尺在格子正上方 %s" % U.rect(ruler))


func _check_drag() -> void:
	print("[自测] 拖放（吸到格子、互换）")
	var floor_card: ClipCard = _card_of(&"four_floor")
	var techno_card: ClipCard = _card_of(&"techno_drum")
	var amen_card: ClipCard = _card_of(&"amen_break")
	# 拖到半路：落点框、拖着走的那张
	await _drag_hold(floor_card.get_global_rect().get_center(), _cell_point(0, 0))
	var data: Variant = get_viewport().gui_get_drag_data()
	ok(data is Dictionary and data.get("kind") == &"card", "从唱片箱拖“四踩鼓”：拖起来了")
	ok(grid.ghost_shown() and grid.ghost_kind() == &"GhostOk", "拖到第 1 轨第 1 段的空格子上：落点框是绿的")
	var preview: Variant = data.get("preview") if data is Dictionary else null
	ok(is_instance_valid(preview) and not (preview as Control).visible, "拖到格子上：跟着鼠标的那张藏起来，换成落点框")
	await _release(_cell_point(0, 0))
	var p0: Placement = arr.at(0, 0)
	ok(p0 != null and p0.clip.id == &"four_floor", "松开：放上了（%s）" % _desc(p0))
	ok(not grid.ghost_shown(), "松开以后落点框收起")
	ok(floor_card.used and (floor_card.get_node("%Mask") as Control).visible, "一场只能放一次：放上去的卡盖上“已放上轨道”")
	await _wait(0.3)
	var v0: ClipBlock = grid.view_of(p0)
	var want: Rect2 = StudioGrid.slot_rect(0, 0)
	ok(v0 != null and v0.position.is_equal_approx(want.position) and v0.size.is_equal_approx(want.size),
		"轨道上的 Clip 正好占满那一格（%s）" % (U.rect(v0) if v0 else "-"))
	ok((v0.get_node("%Tag") as Label).text == "House · 四拍", "Clip 头上写着风格和节奏型「%s」" % (v0.get_node("%Tag") as Label).text)
	# 放过的卡再拖
	var n: int = arr.placements.size()
	await _drag(floor_card.get_global_rect().get_center(), _cell_point(1, 1))
	ok(arr.placements.size() == n, "放过的卡再拖：拖不动")
	ok(s.toast_plate().visible and s.toast_plate().text().contains("一场只能放一次"), "提示“%s”" % s.toast_plate().text())
	# 拖到有 Clip 的格子上
	await _drag_hold(techno_card.get_global_rect().get_center(), _cell_point(0, 0))
	ok(grid.ghost_shown() and grid.ghost_kind() == &"GhostBad", "卡片拖到有 Clip 的格子上：落点框是红的")
	await _release(_cell_point(0, 0))
	ok(arr.placements.size() == n and arr.at(0, 0) == p0, "松开：没放，原来的还在")
	ok(s.toast_plate().text().contains("已经有 Clip"), "提示“%s”" % s.toast_plate().text())
	# 吸到鼠标下面那一格：在第 2 段的右边缘附近松开 → 第 2 段；第 4 段左边缘附近 → 第 4 段
	await _drag(techno_card.get_global_rect().get_center(), g.position + Vector2(SLOT_W * 2.0 - 6.0, TRACK_H * 1.2))
	var p1: Placement = arr.at(1, 1)
	ok(p1 != null and p1.clip.id == &"techno_drum", "在第 2 段右边缘附近松开：吸进第 2 轨第 2 段（%s）" % _desc(p1))
	await _drag(amen_card.get_global_rect().get_center(), g.position + Vector2(SLOT_W * 3.0 + 6.0, TRACK_H * 2.9))
	var p2: Placement = arr.at(2, 3)
	ok(p2 != null and p2.clip.id == &"amen_break", "在第 4 段左边缘附近松开：吸进第 3 轨第 4 段（%s）" % _desc(p2))
	# 挪到空格子
	await _wait(0.3)
	await _drag_hold(v0.get_global_rect().get_center() + Vector2(120.0, 10.0), _cell_point(3, 2))
	ok(grid.ghost_kind() == &"GhostOk", "轨道上的 Clip 拖到空格子上：落点框是绿的")
	await _release(_cell_point(3, 2))
	ok(p0.track == 3 and p0.slot == 2 and arr.at(0, 0) == null, "松开：挪到第 4 轨第 3 段（%s）" % _desc(p0))
	await _wait(0.3)
	ok(v0.position.is_equal_approx(StudioGrid.slot_rect(3, 2).position) and is_equal_approx(v0.modulate.a, 1.0),
		"挪完：Clip 滑到新的格子，不再是淡的（%s）" % U.rect(v0))
	# 拖到别的 Clip 上：互换
	await _drag_hold(v0.get_global_rect().get_center(), _cell_point(1, 1))
	ok(grid.ghost_kind() == &"GhostSwap", "轨道上的 Clip 拖到别的 Clip 上：落点框是金的（互换）")
	await _release(_cell_point(1, 1))
	ok(p0.track == 1 and p0.slot == 1 and p1.track == 3 and p1.slot == 2, "松开：两个互换（%s ⇄ %s）" % [_desc(p0), _desc(p1)])
	await _wait(0.3)
	var v1: ClipBlock = grid.view_of(p1)
	ok(v0.position.is_equal_approx(StudioGrid.slot_rect(1, 1).position) and v1.position.is_equal_approx(StudioGrid.slot_rect(3, 2).position),
		"互换完：两个 Clip 都滑到对方的格子")
	# 右键拿掉
	await _right_click_at(v0.get_global_rect().get_center())
	ok(not arr.placements.has(p0) and not floor_card.used, "右键拿掉：轨道上没了，卡片又能用")
	# 拖回唱片箱拿掉
	var crate: Control = s.get_node("%Crate")
	await _drag_hold(v1.get_global_rect().get_center(), crate.get_global_rect().get_center())
	ok(crate.hint_shown(), "轨道上的 Clip 拖到唱片箱上：盖上“放到这里：从轨道上拿掉”")
	await _release(crate.get_global_rect().get_center())
	ok(not arr.placements.has(p1), "松开：拿掉了")
	ok(not crate.hint_shown(), "松开以后那一层收起")
	s.clear_tracks()
	await _wait(0.4)
	ok(arr.is_empty(), "清空轨道")


func _check_reuse() -> void:
	print("[自测] 一场只能放一次 ⇄ 随便放几次")
	var card: ClipCard = _card_of(&"pluck")
	Game.set_one_use(false)
	await _drag(card.get_global_rect().get_center(), _cell_point(0, 0))
	await _drag(card.get_global_rect().get_center(), _cell_point(1, 0))
	ok(arr.card_uses(card.index) == 2 and not card.used, "随便放几次：同一张放了两次，卡片不盖")
	ok((s.get_node("%CrateCount") as Label).text == "轨道上 2 个 Clip", "唱片箱计数写“%s”" % (s.get_node("%CrateCount") as Label).text)
	Game.set_one_use(true)
	await _frames(2)
	ok(arr.card_uses(card.index) == 1 and card.used, "改回一场只能放一次：多放的拿掉，只留一个，卡片盖上")
	s.clear_tracks()
	await _wait(0.3)


func _check_listen() -> void:
	print("[自测] 试听")
	var card: ClipCard = s.card_at(3)
	_click_at(card.get_global_rect().get_center())
	await _frames(2)
	ok(s.listening() == card and (card.get_node("%Listen") as Control).visible, "点一下卡片：试听，色条上写“试听中”")
	var preview: AudioStreamPlayer = s.get_node("%Preview")
	ok(preview.stream == card.clip.audio, "放的是这张卡的声音")
	_click_at(card.get_global_rect().get_center())
	await _frames(2)
	ok(s.listening() == null and not (card.get_node("%Listen") as Control).visible, "再点一下：停")


## 会变的字：换几种字，量它自己和旁边的东西有没有动。
func _check_fixed_labels() -> void:
	print("[自测] 会变的字不推动旁边")
	var bar_now: Label = s.get_node("%BarNow")
	await _same_layout(bar_now, ["– / 16", "1 / 16", "16 / 16", "8 / 16"], [s.get_node("%Play"), meter, s.get_node(TOP + "Info")])
	var number: Label = meter.get_node("%Number")
	await _same_layout(number, ["0", "7", "1234", "−56"], [meter.get_node("%Bar"), s.get_node("%Play")])
	var status: Label = meter.get_node("%Status")
	await _same_layout(status, ["离通关线还差 400", "过线了，多 7", "离通关线还差 7"], [meter.get_node("%Bar"), number])
	# 通关线的牌子跟着字变大小（牌子），但不推动别的东西、一直对着通关线
	var tag: FitPlate = meter.get_node("%Tag")
	var tag_text: Label = meter.get_node("%TagText")
	var bar_rect: Rect2 = (meter.get_node("%Bar") as Control).get_global_rect()
	var drift: float = 0.0
	for t: String in ["通关线 400", "过线 ✓", "通关线 1200"]:
		tag_text.text = t
		tag.fit()
		await _frames(2)
		drift = maxf(drift, absf(tag.get_global_rect().get_center().x - meter.notch_global().x))
	ok(drift < 1.0 and (meter.get_node("%Bar") as Control).get_global_rect().is_equal_approx(bar_rect),
		"通关线的牌子换字：一直对着通关线（最多偏 %.1f 像素），条不动" % drift)
	meter.setup(level.target)
	var count: Label = s.get_node("%CrateCount")
	await _same_layout(count, ["已放上 0 / 15", "已放上 15 / 15", "轨道上 23 个 Clip"], [s.get_node("%CrateHint")])
	var sub: Label = s.track_head(0).get_node("%Sub")
	await _same_layout(sub, ["空", "3 个 Clip", "十六分琶音", "—"], [s.track_head(0).get_node("%Name")])
	var play: Button = s.get_node("%Play")
	await _same_layout(play, ["▶  演奏", "■  停止"], [s.get_node(TOP + "Transport/Counter")])
	var cell: SegmentCell = s.cell_at(1)
	await _same_layout(cell.get_node("%Score"), ["", "+12", "−130", "≈1234"], [cell.get_node("%Combo"), cell.get_node("%Mult"), cell])
	await _same_layout(cell.get_node("%Mult"), ["", "+50%", "+150% ×4", "×2"], [cell.get_node("%Combo"), cell.get_node("%Score"), cell])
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
			moved.append(["✓", "!", "✗"][state])
	head.reset(false)
	ok(moved.is_empty(), "段落要求的记号 ✓ / ! / ✗ 换来换去，后面的字不动（动了的：%s）" % ("没有" if moved.is_empty() else "、".join(moved)))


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


func _check_rules_panel() -> void:
	print("[自测] 规则表")
	var counts: Array[int] = [0, 0, 0]
	for r: RuleData in Game.rules:
		counts[r.group()] += 1
	var lists: Array = [s.get_node("%StackList"), s.get_node("%ChainList"), s.get_node("%PlaceList")]
	for i: int in 3:
		ok((lists[i] as Container).get_child_count() == counts[i], "%s：%d 条规则" % [RuleData.GROUP_TITLES[i], counts[i]])
	ok((s.get_node("%ComboList") as Container).get_child_count() == Game.combos.size(), "叠那一页也列着组合（%d 个）" % Game.combos.size())
	for i: int in 3:
		_press(s.rule_tab(i))
		await _frames(3)
		var shown: Array[int] = []
		for k: int in 3:
			if s.rule_page(k).visible:
				shown.append(k)
		ok(shown == [i] and s.rule_tab(i).button_pressed, "按“%s”：只显示这一页，按钮按下" % s.rule_tab(i).text)
		await _check_layout("规则表“%s”这一页" % s.rule_tab(i).text)
	_press(s.rule_tab(0))
	await _frames(2)
	var clash: RuleRow = s.rule_row(&"drum_clash")
	ok(clash != null and (clash.get_node("%Text") as Label).text == clash.rule.describe(&"groove") and (clash.get_node("%Points") as Label).text == "−30",
		"鼓打架那一行：「%s」%s" % [(clash.get_node("%Text") as Label).text, (clash.get_node("%Points") as Label).text])


## 编排时预览：每段的组合、规则小牌子和 Scorer 算的（不算机率）一样，会扣分的 Clip 套红框。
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
		for h: Scorer.RuleHit in seg.all_hits():
			if h.points < 0:
				for p: Placement in h.placements:
					if not warned_want.has(p):
						warned_want.append(p)
	ok(bad.is_empty(), "会扣分的示例：每段下面写的规则、分和 Scorer 算的一样%s" % ("" if bad.is_empty() else "（" + "；".join(bad) + "）"))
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
		empty = empty and s.cell_at(i).chip_texts().is_empty() and s.cell_at(i).score_text() == ""
	ok(empty, "关掉预览：每段下面空着")
	s.clear_tracks()
	await _wait(0.3)


## 一段的格子演奏完 / 预览时该有的小牌子：接的规则、叠和位置的规则、段落要求。
func _expected_chips(seg: Scorer.SegmentResult) -> PackedStringArray:
	var out: PackedStringArray = []
	for h: Scorer.RuleHit in seg.all_hits():
		out.append(RuleChip.hit_text(h))
	if seg.section and seg.section.has_need():
		out.append(SegmentCell.need_text(seg))
	return out


## 演奏时每帧看着画面记下来的东西。
class Watch:
	var rows: Dictionary = {}
	var combos: Dictionary = {}
	var banners: Dictionary = {}
	var boundaries: Dictionary = {}
	var hurt: Array = []
	var coins: int = 0
	var bursts: int = 0
	var flash: float = 0.0
	var quaked: bool = false
	var drained: bool = false
	var passed_at: int = -1


func _watch_play() -> Watch:
	var w := Watch.new()
	var layer: Control = s.get_node("%FloatLayer")
	var margin: Control = s.get_node("%Margin")
	var flash_rect: ColorRect = s.get_node("%Flash")
	var drain: Control = meter.get_node("%Drain")
	var home: Vector2 = margin.position
	var start: int = Time.get_ticks_msec()
	while s.mode == 1 and Time.get_ticks_msec() - start < 40000:
		for id: StringName in _rule_ids():
			var row: RuleRow = s.rule_row(id)
			if row and row.lit():
				w.rows[id] = true
		for c: ComboData in Game.combos:
			if s.combo_row(c.id).lit():
				w.combos[c.id] = true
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
		w.flash = maxf(w.flash, flash_rect.color.a)
		w.quaked = w.quaked or not margin.position.is_equal_approx(home)
		w.drained = w.drained or drain.modulate.a > 0.5
		if w.passed_at < 0 and meter.passed:
			w.passed_at = s.banked
		await get_tree().process_frame
	return w


func _rule_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for r: RuleData in Game.rules:
		out.append(r.id)
	return out


## 放完以后：每段的格子、分数条、累计的分都和 Scorer 算的一样。
func _check_after_play(result: Scorer.Result, w: Watch, what: String) -> void:
	var bad: PackedStringArray = []
	for seg: Scorer.SegmentResult in result.segments:
		var cell: SegmentCell = s.cell_at(seg.slot)
		var want_score: String = RuleData.points_text(seg.total) if seg.total != 0 else "0"
		if not seg.clips.is_empty() or seg.total != 0:
			if cell.score_text() != want_score:
				bad.append("第 %d 段的分「%s」≠ %s" % [seg.slot + 1, cell.score_text(), want_score])
		if cell.chip_texts() != _expected_chips(seg):
			bad.append("第 %d 段的小牌子 %s ≠ %s" % [seg.slot + 1, cell.chip_texts(), _expected_chips(seg)])
		if cell.combo_label() != SegmentCell.combo_text(seg):
			bad.append("第 %d 段的组合「%s」≠「%s」" % [seg.slot + 1, cell.combo_label(), SegmentCell.combo_text(seg)])
		var look: StringName = &"SegCellGood" if seg.total > 0 else (&"SegCellBad" if seg.total < 0 else &"SegCell")
		if cell.theme_type_variation != look:
			bad.append("第 %d 段的格子是 %s，该是 %s" % [seg.slot + 1, cell.theme_type_variation, look])
	ok(bad.is_empty(), "%s：每段的格子（分、组合、规则的小牌子、颜色）和 Scorer 算的一样%s" % [what, "" if bad.is_empty() else "（" + "；".join(bad) + "）"])
	ok(s.banked == result.total and meter.value == result.total, "%s：进了分数条的分 %d = 分数条 %d = Scorer 的总分 %d" % [what, s.banked, meter.value, result.total])
	var number: String = "%d" % result.total if result.total >= 0 else "−%d" % -result.total
	ok(meter.number_text() == number, "%s：分数条的数字滚到 %s" % [what, meter.number_text()])
	ok(meter.passed == (result.total >= level.target), "%s：%s通关线（%s）" % [what, "过了" if meter.passed else "没过", meter.status_text()])
	# 规则表、组合表、横幅
	var missing: PackedStringArray = []
	var hit_ids: Dictionary = {}
	for seg: Scorer.SegmentResult in result.segments:
		for h: Scorer.RuleHit in seg.all_hits():
			hit_ids[h.rule.id] = true
			if not w.banners.has(RuleChip.hit_text(h)):
				missing.append("横幅「%s」" % RuleChip.hit_text(h))
		for c: ComboData in [seg.combo, seg.genre_combo]:
			if c and not w.combos.has(c.id):
				missing.append("组合表「%s」没亮" % c.title)
	for id: StringName in hit_ids:
		if not w.rows.has(id):
			missing.append("规则表「%s」没亮" % id)
	ok(missing.is_empty(), "%s：算到的 %d 条规则都打了横幅、规则表那一行亮了，凑成的组合在组合表里亮了%s" % [what, hit_ids.size(), "" if missing.is_empty() else "（" + "，".join(missing) + "）"])
	ok(w.coins > 0, "%s：每小节的金币飞进分数条（看到 %d 次）" % [what, w.coins])


func _check_play_good() -> void:
	print("[自测] 演奏：好的示例")
	s.demo_good()
	await _wait(0.4)
	ok(arr.placements.size() == Demos.GOOD.size(), "好的示例：%d 个 Clip 都放上了" % Demos.GOOD.size())
	await _check_layout("摆满了的时候")
	Game.set_speed(8.0)
	var clock: GigClock = s.gig_clock()
	_key(KEY_SPACE)
	await _frames(2)
	ok(s.mode == 1 and clock.running, "按空格：开始演奏")
	ok((s.get_node("%Play") as Button).text == "■  停止", "演奏按钮变成“■ 停止”")
	ok(grid.locked and s.card_at(5).locked, "演奏时轨道和唱片箱锁住")
	var w: Watch = await _watch_play()
	ok(s.mode == 2, "放完出结果")
	var result: Scorer.Result = s.last_result
	await _check_after_play(result, w, "好的示例")
	ok(result.rules(-1) == 0 and w.hurt.is_empty(), "好的示例：没有扣分，没有 Clip 抖红框")
	ok(w.boundaries.has(&"BoundaryGood") and not w.boundaries.has(&"BoundaryBad"), "两段之间接得好：那条线亮绿的")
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
	ok((s.get_node("%Play") as Button).text == "▶  演奏" and not grid.locked and s.cell_at(2).score_text() == "", "按钮、锁、每段的格子都复原")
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
	ok(w.boundaries.has(&"BoundaryBad"), "两段之间接得不好：那条线亮红的")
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
	ok(s.mode == 0 and not clock.running and not (s.get_node("%Playhead") as Control).visible, "演奏到第 6 小节按“停止”：回到编排，播放头收起")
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
	ok(s.mode == 0 and s.toast_plate().text().contains("先从唱片箱"), "轨道是空的按空格：不演奏，提示“%s”" % s.toast_plate().text())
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
	var clash: RuleRow = s.rule_row(&"drum_clash")
	_press(panel.get_node("%DrumGenre"))
	await _frames(2)
	ok(Game.drum_by == &"genre" and (clash.get_node("%Text") as Label).text == clash.rule.describe(&"genre"),
		"鼓打架按“风格不同”：规则表写「%s」" % (clash.get_node("%Text") as Label).text)
	_press(panel.get_node("%DrumAny"))
	await _frames(2)
	ok(Game.drum_by == &"any", "鼓打架按“任何两个不同的鼓”")
	_press(panel.get_node("%DrumGroove"))
	_press(panel.get_node("%PenaltyHeavy"))
	await _frames(2)
	ok(is_equal_approx(Game.penalty_scale, 2.0) and (clash.get_node("%Points") as Label).text == "−60", "扣分力度“重 ×2”：鼓打架写 %s" % (clash.get_node("%Points") as Label).text)
	_press(panel.get_node("%PenaltyMid"))
	await _frames(2)
	ok(is_equal_approx(Game.penalty_scale, 1.0) and Game.drum_by == &"groove", "切回“中 ×1”、“节奏型不同”")
	_press(panel.get_node("%Target500"))
	await _frames(2)
	ok(level.target == 500 and (meter.get_node("%TagText") as Label).text == "通关线 500", "按通关线 500：分数条上写“%s”" % (meter.get_node("%TagText") as Label).text)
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
	var p: Placement = arr.at(1, 2)
	var view: ClipBlock = grid.view_of(p) if p else null
	ok(view != null, "第 2 轨第 3 段上有 Clip（%s）" % _desc(p))
	if view == null:
		return
	await _rest_on(view.get_global_rect().get_center() + Vector2(0, 8))
	var frame: Control = _tip.frame()
	var card: ClipCard = null
	for child: Node in frame.get_children():
		if child is ClipCard:
			card = child
	ok(frame.visible and card != null and card.clip == p.clip, "鼠标停在轨道上的 Clip 上：tooltip 是它的卡片（%s）" % (card.clip.title if card else "-"))
	if card:
		await _check_layout_of(frame, "Clip 的 tooltip")
	_press(s.rule_tab(1))
	await _frames(2)
	var row: RuleRow = s.rule_row(&"detonate")
	await _rest_on(row.get_global_rect().get_center())
	ok(frame.visible and _tip.shown_text().begins_with(row.rule.title), "鼠标停在规则表的一行上：tooltip「%s」" % _tip.shown_text().replace("\n", " / "))
	await _check_layout_of(frame, "规则的 tooltip")
	_move(Vector2(960, 1075))
	await _frames(3)
	ok(not frame.visible, "鼠标移开：tooltip 收起")
	_press(s.rule_tab(0))


## 鼠标挪到 at 停住，等 tooltip 出来（tooltip 按真实时间等）。
func _rest_on(at: Vector2) -> void:
	_move(at)
	await _frames(2)
	_move(at + Vector2(2, 0))
	await get_tree().create_timer(0.8, true, false, true).timeout
