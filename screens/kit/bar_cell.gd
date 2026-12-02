class_name BarCell
extends PanelContainer
## 编排区最下面一排：每小节一格（宽度跟着格子的小节宽，字放不下就截掉，不把格子撑宽）。节点在 bar_cell.tscn。
## - 演奏时放完一小节，这一格弹出这一小节的分、凑成的组合、加成（settle）；正在放的那一格亮着框（set_now）。
## - 编排时（调试面板开了“编排时显示组合”）先写着这一小节会凑成什么组合（preview）。


func clear() -> void:
	(%Score as Label).text = ""
	(%Combo as Label).text = ""
	(%Bonus as Label).text = ""
	theme_type_variation = &"BarCell"
	modulate = Color.WHITE


func set_now(on: bool) -> void:
	theme_type_variation = &"BarCellNow" if on else &"BarCell"


## 编排时的预览：只有组合，没有分。
func preview(combo: ComboData, genre_combo: ComboData) -> void:
	clear()
	(%Combo as Label).text = combo_names(combo, genre_combo)
	var bonus: int = (combo.bonus if combo else 0) + (genre_combo.bonus if genre_combo else 0)
	(%Bonus as Label).text = "+%d%%" % bonus if bonus > 0 else ""


## 这一小节结算完：分、组合、加成和倍数。
func settle(r: Scorer.BarResult) -> void:
	set_now(false)
	(%Score as Label).text = "+%d" % r.score
	(%Combo as Label).text = combo_names(r.combo, r.genre_combo)
	var parts: PackedStringArray = []
	if r.bonus > 0:
		parts.append("+%d%%" % r.bonus)
	if not is_equal_approx(r.mult, 1.0):
		parts.append("×%s" % ClipData._num(r.mult))
	(%Bonus as Label).text = " ".join(parts)
	Fx.pop(%Score as Control, 1.45, 0.25)


static func combo_names(combo: ComboData, genre_combo: ComboData) -> String:
	var names: PackedStringArray = []
	if combo:
		names.append(combo.title)
	if genre_combo:
		names.append(genre_combo.title)
	return "·".join(names)


func score_text() -> String:
	return (%Score as Label).text


func combo_text() -> String:
	return (%Combo as Label).text
