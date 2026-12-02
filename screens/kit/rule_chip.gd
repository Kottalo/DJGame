class_name RuleChip
extends PanelContainer
## 段落格里的小牌子：算到的一条规则（“引爆 +40”“鼓打架 −30”）或者段落要求（“达成 +60”）。加分绿、扣分红。
## 大小跟着字（放在 HFlowContainer 里，容器按最小尺寸排）。鼠标停住时 tooltip 是这条规则写成一句。节点在 rule_chip.tscn。


func show_chip(text: String, points: int, tip: String = "") -> void:
	var bad: bool = points < 0
	theme_type_variation = &"ChipMinus" if bad else &"ChipPlus"
	var label: Label = %Text
	label.theme_type_variation = &"ChipMinusText" if bad else &"ChipPlusText"
	label.text = text
	tooltip_text = tip


## 一条规则的牌子的字：“引爆 +40”“顺接 ×2 +20”。
static func hit_text(hit: Scorer.RuleHit) -> String:
	return "%s %s" % [hit.title(), RuleData.points_text(hit.points)]


func text() -> String:
	return (%Text as Label).text
