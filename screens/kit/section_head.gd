class_name SectionHead
extends PanelContainer
## Tracklist 一段的段头（霓虹）：黄色横条写段名，有要求的段在右边挂一个标签“! 要 Trance · Lead”。节点在 section_head.tscn。
## - 编排时，标签跟着编排变：放上了合要求的 Clip 变绿、记号 ✓；还没有是粉的、记号 !（set_met）。
## - 演奏到这一段结束时结算：达成整条变绿、没达成变红，弹一下（settle）；回去改编排时复原（reset）。
## 记号的宽度固定，换记号后面的字不动。加成多少写在 tooltip 里。

var section: SectionData


func show_section(s: SectionData) -> void:
	section = s
	(%Name as Label).text = s.title()
	var need: bool = s.has_need()
	(%Need as Control).visible = need
	if need:
		(%NeedText as Label).text = "要 " + s.need_text()
		tooltip_text = "%s\n这一段里要放上 %s 的 Clip。\n>达成 +%d%% · 没达成 −%d%%" % [s.title(), s.need_text(), s.bonus, s.penalty]
	else:
		tooltip_text = "%s\n这一段没有要求，随便放。" % s.title()
	theme_type_variation = &"SectionHead"
	set_met(false)


## 编排时：要求达成了没有。
func set_met(met: bool) -> void:
	if section == null or not section.has_need():
		return
	var was: String = (%Mark as Label).text
	(%Need as PanelContainer).theme_type_variation = &"NeedTagOk" if met else &"NeedTag"
	(%Mark as Label).text = "✓" if met else "!"
	if met and was != "✓":
		Fx.pop(%Need as Control, 1.2, 0.22)


## 演奏到这一段结束：结算的样子。
func settle(met: bool) -> void:
	theme_type_variation = &"SectionHeadOk" if met else &"SectionHeadFail"
	if section.has_need():
		(%Need as PanelContainer).theme_type_variation = &"NeedTagOk" if met else &"NeedTagFail"
		(%Mark as Label).text = "✓" if met else "✗"
	Fx.pop(self, 1.06, 0.25)


## 回到编排的样子。
func reset(met: bool) -> void:
	theme_type_variation = &"SectionHead"
	scale = Vector2.ONE
	set_met(met)
