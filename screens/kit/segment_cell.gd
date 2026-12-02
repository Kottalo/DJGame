class_name SegmentCell
extends PanelContainer
## 编排区最下面一排：每一段一格（和上面一列一样宽）。节点在 segment_cell.tscn，小牌子是 rule_chip.tscn。
## - 演奏时：放着的那一段亮框（set_now）；一小节一小节进的分在左边涨上去（set_score）；
##   一段放完：组合和倍数写出来（show_combo），算到的规则、段落要求一个一个冒成小牌子（add_chip），最后整格定下来（settle）。
## - 编排时（调试面板开了“编排时预览”）：写着这一段会凑成的组合、会算到的规则（preview，不算机率）。
## 左边的分、右边的加成都有固定的宽度，字变了不挪动别的东西。

@export var chip_scene: PackedScene

## 这一段到现在进了几分（演奏时）。
var score: int = 0


func clear() -> void:
	score = 0
	(%Score as Label).text = ""
	(%Score as Label).theme_type_variation = &"SegScore"
	(%Combo as Label).text = ""
	(%Mult as Label).text = ""
	for chip: Node in (%Chips as Container).get_children():
		chip.queue_free()
	theme_type_variation = &"SegCell"
	tooltip_text = ""


func set_now(on: bool) -> void:
	theme_type_variation = &"SegCellNow" if on else &"SegCell"


## 这一段进了 n 分（一小节一小节的，或者放完时的组合、规则、要求）。
func add_score(n: int, pop: bool = true) -> void:
	score += n
	var label: Label = %Score
	label.text = RuleData.points_text(score) if score != 0 else "0"
	label.theme_type_variation = &"SegScoreBad" if score < 0 else &"SegScore"
	if pop and n != 0:
		Fx.pop(label, 1.3 if n > 0 else 0.85, 0.22)


## 组合和倍数（演奏时一段放完、编排时预览）。
func show_combo(seg: Scorer.SegmentResult) -> void:
	(%Combo as Label).text = combo_text(seg)
	(%Mult as Label).text = mult_text(seg)


## 冒一个小牌子：一条规则或者段落要求。
func add_chip(text: String, points: int, tip: String = "", pop: bool = true) -> RuleChip:
	var chip: RuleChip = chip_scene.instantiate()
	(%Chips as Container).add_child(chip)
	chip.show_chip(text, points, tip)
	if pop:
		# 等容器排好（下一帧才有大小）再以中心弹
		chip.modulate.a = 0.0
		var t: Tween = chip.create_tween()
		t.tween_interval(0.02)
		t.tween_callback(func() -> void: Fx.pop(chip, 1.35, 0.22))
		t.parallel().tween_property(chip, "modulate:a", 1.0, 0.12)
	return chip


## 这一段结算完：整格按分数的正负换个颜色（0 分的不换），分数弹一下。
func settle(total: int) -> void:
	if total > 0:
		theme_type_variation = &"SegCellGood"
	elif total < 0:
		theme_type_variation = &"SegCellBad"
	else:
		theme_type_variation = &"SegCell"
	Fx.pop(%Score as Control, 1.5, 0.3)


## 编排时的预览：组合、倍数、会算到的规则（灰色的分是这样摆大概能拿的，不算机率）。
func preview(seg: Scorer.SegmentResult, drum_by: StringName) -> void:
	clear()
	if seg.clips.is_empty() and seg.all_hits().is_empty():
		return
	var label: Label = %Score
	label.theme_type_variation = &"SegScoreDim"
	label.text = "≈%d" % seg.total
	show_combo(seg)
	for hit: Scorer.RuleHit in seg.all_hits():
		add_chip(RuleChip.hit_text(hit), hit.points, rule_tip(hit.rule, drum_by), false)
	if seg.section and seg.section.has_need():
		add_chip(need_text(seg), seg.need_delta, "", false)


static func combo_text(seg: Scorer.SegmentResult) -> String:
	var names: PackedStringArray = []
	for c: ComboData in [seg.combo, seg.genre_combo]:
		if c:
			names.append(c.title)
	return " · ".join(names)


static func mult_text(seg: Scorer.SegmentResult) -> String:
	var parts: PackedStringArray = []
	if seg.bonus > 0:
		parts.append("+%d%%" % seg.bonus)
	if not is_equal_approx(seg.mult, 1.0):
		parts.append("×%s" % ClipData._num(seg.mult))
	return " ".join(parts)


## 段落要求的牌子：“达成 +60”“没达成 −30”（扣成负的那一段，要求按 0 算：只写“没达成”）。
static func need_text(seg: Scorer.SegmentResult) -> String:
	var word: String = "达成" if seg.met else "没达成"
	return word if seg.need_delta == 0 else "%s %s" % [word, RuleData.points_text(seg.need_delta)]


static func rule_tip(rule: RuleData, drum_by: StringName) -> String:
	return "%s\n%s" % [rule.title, rule.describe(drum_by)]


func score_text() -> String:
	return (%Score as Label).text


func combo_label() -> String:
	return (%Combo as Label).text


func chip_texts() -> PackedStringArray:
	var out: PackedStringArray = []
	for chip: Node in (%Chips as Container).get_children():
		if chip is RuleChip and not chip.is_queued_for_deletion():
			out.append((chip as RuleChip).text())
	return out
