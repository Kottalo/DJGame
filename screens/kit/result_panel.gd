class_name ResultPanel
extends Control
## 演出放完的结果：通关没有、总分（滚上去）、通关线，分是怎么来的：
## 音乐（Clip、组合、倍数）、加分的规则、扣分的规则、每一段要求达成 / 没达成加减的分。
## 两个按钮：回去改编排（编排留着）、清空重来。节点在 result_panel.tscn，一行一行的明细是 result_line.tscn。

signal back_requested
signal fresh_requested

@export var line_scene: PackedScene

var _tween: Tween
var _shown: float = 0.0


func _ready() -> void:
	(%Back as Button).pressed.connect(back_requested.emit)
	(%Fresh as Button).pressed.connect(fresh_requested.emit)


func open(level: LevelData, result: Scorer.Result) -> void:
	var passed: bool = result.total >= level.target
	(%Title as Label).text = "通关！" if passed else "没通关"
	(%Sub as Label).text = "%s · %s" % [level.title, level.venue]
	var gap: String = "多了 %d" % (result.total - level.target) if passed else "还差 %d" % (level.target - result.total)
	(%Target as Label).text = "通关线 %d · %s" % [level.target, gap]
	var lines: VBoxContainer = %Lines
	for child: Node in lines.get_children():
		child.queue_free()
	var rows: Array[Control] = [_line("音乐（Clip、组合、倍数）", signed(result.music()), &"HeaderLabel")]
	var plus: int = result.rules(1)
	var minus: int = result.rules(-1)
	rows.append(_line("加分的规则", signed(plus), &"PlateGood" if plus > 0 else &"DimLabel"))
	rows.append(_line("扣分的规则", signed(minus), &"PlateBad" if minus < 0 else &"DimLabel"))
	for seg: Scorer.SegmentResult in result.segments:
		if seg.section == null or not seg.section.has_need():
			continue
		var label: String = "%s · 要 %s · %s" % [seg.section.title(), seg.section.need_text(), "达成" if seg.met else "没达成"]
		rows.append(_line(label, signed(seg.need_delta), &"PlateGood" if seg.met else &"PlateBad"))
	visible = true
	modulate.a = 0.0
	var card: Control = %Card
	_shown = 0.0
	(%Total as Label).text = "0"
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 1.0, 0.2)
	_tween.parallel().tween_property(card, "scale", Vector2.ONE, 0.3).from(Vector2.ONE * 0.92).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_method(_set_total, 0.0, float(result.total), 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	for i: int in rows.size():
		rows[i].modulate.a = 0.0
		_tween.parallel().tween_property(rows[i], "modulate:a", 1.0, 0.2).set_delay(0.08 * i)
	await get_tree().process_frame
	if is_instance_valid(card):
		card.pivot_offset = card.size / 2.0


func close() -> void:
	if _tween:
		_tween.kill()
	visible = false


func total_text() -> String:
	return (%Total as Label).text


## 明细的每一行：[左边的字, 右边的分]（自测用）。
func line_texts() -> Array:
	var out: Array = []
	for row: Node in (%Lines as Container).get_children():
		if not row.is_queued_for_deletion():
			out.append([(row.get_node("%Name") as Label).text, (row.get_node("%Value") as Label).text])
	return out


## 带正负号的整数（减号用 −）。
static func signed(n: int) -> String:
	return RuleData.points_text(n) if n != 0 else "0"


func _set_total(v: float) -> void:
	_shown = v
	var n: int = roundi(v)
	(%Total as Label).text = "%d" % n if n >= 0 else "−%d" % -n


func _line(caption: String, value: String, value_type: StringName) -> Control:
	var row: Control = line_scene.instantiate()
	(%Lines as Container).add_child(row)
	(row.get_node("%Name") as Label).text = caption
	var label: Label = row.get_node("%Value")
	label.text = value
	label.theme_type_variation = value_type
	return row
