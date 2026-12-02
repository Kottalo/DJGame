class_name ResultPanel
extends Control
## 演出放完的结果：过没过关、总分（滚上去）、目标、分是怎么来的（每小节的分加起来、每一段达成 / 没达成加减的分）。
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
	(%Title as Label).text = "过关！" if passed else "没到目标分"
	(%Sub as Label).text = "%s · %s" % [level.title, level.venue]
	(%Target as Label).text = "目标 %d · %s" % [level.target, "多了 %d" % (result.total - level.target) if passed else "还差 %d" % (level.target - result.total)]
	var lines: VBoxContainer = %Lines
	for child: Node in lines.get_children():
		child.queue_free()
	var bars_sum: int = 0
	for r: Scorer.BarResult in result.bars:
		bars_sum += r.score
	var rows: Array[Control] = [_line("每小节的分加起来", "%d" % bars_sum, &"HeaderLabel")]
	for s: Scorer.SectionResult in result.sections:
		if not s.section.has_need():
			continue
		var label: String = "%s · %s · %s" % [s.section.title(), s.section.need_text(), "达成" if s.met else "没达成"]
		rows.append(_line(label, signed(s.delta), &"PlateGood" if s.met else &"PlateBad"))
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
	for row: Control in rows:
		row.modulate.a = 0.0
		_tween.parallel().tween_property(row, "modulate:a", 1.0, 0.2).set_delay(0.08 * rows.find(row))
	await get_tree().process_frame
	if is_instance_valid(card):
		card.pivot_offset = card.size / 2.0


func close() -> void:
	if _tween:
		_tween.kill()
	visible = false


func total_text() -> String:
	return (%Total as Label).text


## 带正负号的整数（减号用 −）。
static func signed(n: int) -> String:
	if n > 0:
		return "+%d" % n
	if n < 0:
		return "−%d" % -n
	return "0"


func _set_total(v: float) -> void:
	_shown = v
	(%Total as Label).text = "%d" % roundi(v)


func _line(caption: String, value: String, value_type: StringName) -> Control:
	var row: Control = line_scene.instantiate()
	(%Lines as Container).add_child(row)
	(row.get_node("%Name") as Label).text = caption
	var label: Label = row.get_node("%Value")
	label.text = value
	label.theme_type_variation = value_type
	return row
