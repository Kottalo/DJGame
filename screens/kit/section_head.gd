class_name SectionHead
extends PanelContainer
## 编排区最上面的一段（前奏、铺垫、高潮……）：名字、要求、达成 / 没达成各是多少。节点在 section_head.tscn。
## - 编排时，要求的小牌子跟着编排变：放上了合要求的 Clip 是绿的 ✓，还没有是黄的 !（set_met）。
## - 演奏到这一段结束时结算：达成整块变绿、没达成变红（settle）；回去改编排时复原（reset）。

var section: SectionData


func show_section(s: SectionData) -> void:
	section = s
	(%Name as Label).text = s.title()
	(%Tag as Label).text = s.tag()
	var need: bool = s.has_need()
	(%Need as Control).visible = need
	(%Stakes as Control).visible = need
	(%Free as Control).visible = not need
	if need:
		(%NeedText as Label).text = "需要 " + s.need_text()
		(%Stakes as Label).text = "达成 +%d%% · 没达成 −%d%%" % [s.bonus, s.penalty]
		tooltip_text = "%s\n这一段里要放上 %s 的 Clip。\n>达成有加成，没达成会扣分" % [s.title(), s.need_text()]
	else:
		tooltip_text = "%s\n这一段没有要求，随便放。" % s.title()
	theme_type_variation = &"SectionHead"
	set_met(false)


## 编排时：要求达成了没有。
func set_met(met: bool) -> void:
	if section == null or not section.has_need():
		return
	(%Need as PanelContainer).theme_type_variation = &"NeedChipOk" if met else &"NeedChipWarn"
	(%Mark as Label).text = "✓" if met else "!"


## 演奏到这一段结束：结算的样子。
func settle(met: bool) -> void:
	theme_type_variation = &"SectionHeadOk" if met else &"SectionHeadFail"
	if section.has_need():
		(%Need as PanelContainer).theme_type_variation = &"NeedChipOk" if met else &"NeedChipFail"
		(%Mark as Label).text = "✓" if met else "✗"
	Fx.pop(self, 1.04, 0.25)


## 回到编排的样子。
func reset(met: bool) -> void:
	theme_type_variation = &"SectionHead"
	scale = Vector2.ONE
	set_met(met)
