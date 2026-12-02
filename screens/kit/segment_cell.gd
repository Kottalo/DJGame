class_name SegmentCell
extends HBoxContainer
## Tracklist 一段下面的“段得分”（霓虹）：黄色小字、一个圆章写分数、凑成的组合、倍数。节点在 segment_cell.tscn（和上面一列一样宽）。
## - 演奏时：放着的那一段圆章亮青色（set_now）；一小节一小节进的分在圆章里涨上去（add_score）；
##   一段放完：组合和倍数写出来（show_combo），算到的规则、段落要求一条一条记下（add_chip：圆章闪一下，写进 tooltip），最后定下来（settle：正分金色、负分红色）。
## - 编排时（调试面板开了“编排时预览”）：灰色的分是这样摆大概能拿的（preview，不算机率）。
## 分数、组合、倍数的 Label 都有固定的宽度，字变了不挪动别的东西。

## 圆章现在的样子（自测看这个）。
enum State { IDLE, NOW, GOOD, BAD }

## 还没有分的时候圆章里写什么（灰的）。
const EMPTY := "–"

## 这一段到现在进了几分（演奏时）。
var score: int = 0
var state: State = State.IDLE

var _chips: Array[Dictionary] = []
var _badge_tween: Tween


func clear() -> void:
	score = 0
	_chips.clear()
	(%Score as Label).text = EMPTY
	(%Combo as Label).text = ""
	(%Mult as Label).text = ""
	_set_state(State.IDLE)
	(%Score as Label).theme_type_variation = &"SegNumberDim"
	tooltip_text = ""


func set_now(on: bool) -> void:
	_set_state(State.NOW if on else State.IDLE)


## 这一段进了 n 分（一小节一小节的，或者放完时的组合、规则、要求）。
func add_score(n: int, pop: bool = true) -> void:
	score += n
	var label: Label = %Score
	label.text = RuleData.points_text(score) if score != 0 else "0"
	label.theme_type_variation = &"SegNumberBad" if score < 0 else &"SegNumber"
	if pop and n != 0:
		Fx.pop(%Badge as Control, 1.22 if n > 0 else 0.86, 0.22)


## 组合和倍数（演奏时一段放完、编排时预览）。
func show_combo(seg: Scorer.SegmentResult) -> void:
	(%Combo as Label).text = combo_text(seg)
	(%Mult as Label).text = mult_text(seg)
	if (%Mult as Label).text != "":
		Fx.pop(%Mult as Control, 1.35, 0.25)


## 记一条：一条规则或者段落要求。圆章闪一下（加分金、扣分红），写进 tooltip。
func add_chip(text: String, points: int, tip: String = "", pop: bool = true) -> void:
	_chips.append({"text": "%s %s" % [text, RuleData.points_text(points)] if points != 0 else text, "tip": tip})
	_update_tip()
	if pop:
		_flash_badge(Color(1, 0.58, 0.1) if points >= 0 else Color(1, 0.2, 0.38))


## 这一段结算完：圆章按分数的正负换个颜色（0 分的不换），弹一下。
func settle(total: int) -> void:
	if total > 0:
		_set_state(State.GOOD)
		(%Score as Label).theme_type_variation = &"SegNumberGood"
	elif total < 0:
		_set_state(State.BAD)
		(%Score as Label).theme_type_variation = &"SegNumberBad"
	else:
		_set_state(State.IDLE)
	Fx.pop(%Badge as Control, 1.45, 0.3)


## 编排时的预览：组合、倍数、会算到的规则（灰色的分是这样摆大概能拿的，不算机率）。
func preview(seg: Scorer.SegmentResult, drum_by: StringName) -> void:
	clear()
	if seg.clips.is_empty() and seg.all_hits().is_empty():
		return
	var label: Label = %Score
	label.theme_type_variation = &"SegNumberDim"
	label.text = "≈%d" % seg.total
	(%Combo as Label).text = combo_text(seg)
	(%Mult as Label).text = mult_text(seg)
	for hit: Scorer.RuleHit in seg.all_hits():
		add_chip(hit.title(), hit.points, rule_tip(hit.rule, drum_by), false)
	if seg.section and seg.section.has_need():
		add_chip(need_text(seg), 0, "", false)


## 一条规则算到了：“打架 −20”。
static func hit_text(hit: Scorer.RuleHit) -> String:
	return "%s %s" % [hit.title(), RuleData.points_text(hit.points)]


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


## 段落要求的那一条：“达成 +60”“没达成 −30”（扣成负的那一段，要求按 0 算：只写“没达成”）。
static func need_text(seg: Scorer.SegmentResult) -> String:
	var word: String = "达成" if seg.met else "没达成"
	return word if seg.need_delta == 0 else "%s %s" % [word, RuleData.points_text(seg.need_delta)]


static func rule_tip(rule: RuleData, drum_by: StringName) -> String:
	return "%s\n%s" % [rule.title, rule.describe(drum_by)]


func score_text() -> String:
	return (%Score as Label).text


func combo_label() -> String:
	return (%Combo as Label).text


func mult_label() -> String:
	return (%Mult as Label).text


func chip_texts() -> PackedStringArray:
	var out: PackedStringArray = []
	for chip: Dictionary in _chips:
		out.append(chip.text)
	return out


func _set_state(s: State) -> void:
	state = s
	var badge: PanelContainer = %Badge
	match s:
		State.NOW:
			badge.theme_type_variation = &"SegBadgeNow"
		State.GOOD:
			badge.theme_type_variation = &"SegBadgeGood"
		State.BAD:
			badge.theme_type_variation = &"SegBadgeBad"
		_:
			badge.theme_type_variation = &"SegBadge"


func _flash_badge(color: Color) -> void:
	var badge: Control = %Badge
	if _badge_tween:
		_badge_tween.kill()
	badge.modulate = Color(1, 1, 1).lerp(color, 0.5) * 1.6
	_badge_tween = create_tween()
	_badge_tween.tween_property(badge, "modulate", Color.WHITE, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	Fx.pop(badge, 1.25, 0.2)


func _update_tip() -> void:
	var lines: PackedStringArray = ["这一段算到的"]
	for chip: Dictionary in _chips:
		lines.append(chip.text)
	tooltip_text = "\n".join(lines)
