class_name ComboRow
extends PanelContainer
## 组合表的一行：名字、要哪些音部（音部的小牌子，part_chip.tscn）、加成。节点在 combo_row.tscn。
## 演奏时这一小节凑成了它，就亮一下（flash）。

@export var chip_scene: PackedScene

var combo: ComboData
var _tween: Tween


func show_combo(c: ComboData) -> void:
	combo = c
	(%Name as Label).text = c.title
	(%Bonus as Label).text = "+%d%%" % c.bonus
	var chips: Container = %Chips
	for child: Node in chips.get_children():
		child.queue_free()
	var rule: Label = %Rule
	if c.kind == ComboData.Kind.SAME_GENRE:
		chips.visible = false
		rule.visible = true
		rule.text = "%d 个以上，同一种风格" % c.min_clips
		tooltip_text = "%s\n同一小节里至少 %d 个 Clip，而且都是同一种风格。\n>可以和音部的组合一起算" % [c.title, c.min_clips]
		return
	chips.visible = true
	rule.visible = false
	var ids: Array[StringName] = []
	for id: StringName in c.needs:
		ids.append(id)
	ids.sort_custom(func(a: StringName, b: StringName) -> bool: return _order(a) < _order(b))
	var names: PackedStringArray = []
	for id: StringName in ids:
		var chip: PartChip = chip_scene.instantiate()
		chips.add_child(chip)
		chip.show_part(Catalog.part(id), c.needs[id])
		names.append(Catalog.part_title(id) if c.needs[id] <= 1 else "%d 个 %s" % [c.needs[id], Catalog.part_title(id)])
	tooltip_text = "%s\n同一小节里同时有 %s。\n>一小节只算凑成的组合里最好的一个" % [c.title, "、".join(names)]


## 这一小节凑成了它：亮一下，再暗回去。
func flash() -> void:
	if _tween:
		_tween.kill()
	theme_type_variation = &"ComboRowLit"
	Fx.pop(%Bonus as Control, 1.35, 0.25)
	_tween = create_tween()
	_tween.tween_interval(0.7)
	_tween.tween_callback(func() -> void: theme_type_variation = &"ComboRow")


func lit() -> bool:
	return theme_type_variation == &"ComboRowLit"


func _order(id: StringName) -> int:
	var p: PartData = Catalog.part(id)
	return p.order if p else 99
