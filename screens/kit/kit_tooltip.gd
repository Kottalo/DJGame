class_name KitTooltip
extends VBoxContainer
## tooltip 的内容（外框是主题里的 TooltipPanel）。控件照常写 tooltip_text，tooltip 层（ui/tip_layer.gd）用它造内容。
## tooltip_text 的写法：第一行是标题；后面几行是说明；以“>”开头的行是补充（换颜色，放当前状态之类）。
## 每行都放得下就不折行（框跟着字缩小），有放不下的就按 WRAP_WIDTH 折行。节点在 tooltip.tscn。

const SCENE_PATH := "res://screens/kit/tooltip.tscn"
const WRAP_WIDTH := 300.0


static func make(text: String) -> KitTooltip:
	var tip: KitTooltip = (load(SCENE_PATH) as PackedScene).instantiate()
	tip.fill(text)
	return tip


func fill(text: String) -> void:
	var lines: PackedStringArray = text.strip_edges().split("\n")
	var body: PackedStringArray = []
	var notes: PackedStringArray = []
	for i: int in range(1, lines.size()):
		var line: String = lines[i].strip_edges()
		if line.begins_with(">"):
			notes.append(line.trim_prefix(">").strip_edges())
		elif line != "":
			body.append(line)
	(%Title as Label).text = lines[0]
	_set_text(%Body as Label, "\n".join(body))
	_set_text(%Note as Label, "\n".join(notes))
	(%Rule as Control).visible = not body.is_empty() or not notes.is_empty()


## 按显示宽度判断要不要折行（中英文一个字宽窄不同，不能按字数算）。
func _set_text(label: Label, text: String) -> void:
	label.text = text
	label.visible = text != ""
	var font: Font = label.get_theme_font("font")
	var font_size: int = label.get_theme_font_size("font_size")
	var longest: float = 0.0
	for line: String in text.split("\n"):
		longest = maxf(longest, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
	var wrap: bool = longest > WRAP_WIDTH
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	label.custom_minimum_size.x = WRAP_WIDTH if wrap else 0.0
