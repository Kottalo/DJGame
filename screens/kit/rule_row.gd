class_name RuleRow
extends PanelContainer
## 规则表的一行：名字、写成一句的规则、加几分 / 扣几分（绿 / 红；扣的分按现在的扣分力度写）。节点在 rule_row.tscn。
## 演奏时算到了它就亮一下（加分的亮蓝框、扣分的亮红框）。

const WHEN := {
	RuleData.Group.STACK: "这一段放完时算",
	RuleData.Group.CHAIN: "后一段开始的那一下算",
	RuleData.Group.PLACE: "这一段放完时算",
}

var rule: RuleData
var _tween: Tween


func show_rule(r: RuleData, drum_by: StringName, penalty_scale: float = 1.0) -> void:
	rule = r
	(%Name as Label).text = r.title
	(%Text as Label).text = r.describe(drum_by)
	var points: Label = %Points
	points.text = RuleData.points_text(roundi(r.points * penalty_scale) if r.is_penalty() else r.points)
	points.theme_type_variation = &"RuleMinus" if r.is_penalty() else &"RulePlus"
	tooltip_text = "%s\n%s\n>%s" % [r.title, "扣分的规则" if r.is_penalty() else "加分的规则", WHEN[r.group()]]


## 算到了：亮一下，再暗回去。
func flash() -> void:
	if _tween:
		_tween.kill()
	theme_type_variation = &"ComboRowBad" if rule and rule.is_penalty() else &"ComboRowLit"
	Fx.pop(%Points as Control, 1.35, 0.25)
	_tween = create_tween()
	_tween.tween_interval(0.8)
	_tween.tween_callback(func() -> void: theme_type_variation = &"ComboRow")


func lit() -> bool:
	return theme_type_variation != &"ComboRow"
