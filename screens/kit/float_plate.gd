class_name FloatPlate
extends FitPlate
## 飘起来的小牌子（“+3”“升调 ×2”“达成 +40”）、一段放完时的横幅（组合、规则）和画面上方的提示（toast）。
## 大小跟着字（FitPlate），节点在 float_plate.tscn。look 选主题里的哪一种牌子和字（样子都在主题里）。

enum Look { SCORE, NOTE, GOOD, BAD, TOAST, COMBO, BIG, GOOD_BIG, BAD_BIG }

## look → [牌子的主题类型, 字的主题类型]
const LOOKS := {
	Look.SCORE: [&"FloatPlate", &"PlateText"],
	Look.NOTE: [&"NotePlate", &"PlateNote"],
	Look.GOOD: [&"GoodPlate", &"PlateGood"],
	Look.BAD: [&"BadPlate", &"PlateBad"],
	Look.TOAST: [&"Toast", &"ToastText"],
	Look.COMBO: [&"ComboPlate", &"PlateCombo"],
	Look.BIG: [&"ComboPlate", &"PlateBig"],
	Look.GOOD_BIG: [&"GoodBanner", &"PlateGoodBig"],
	Look.BAD_BIG: [&"BadBanner", &"PlateBadBig"],
}

var _tween: Tween


func set_look(look: Look) -> void:
	theme_type_variation = LOOKS[look][0]
	(%Text as Label).theme_type_variation = LOOKS[look][1]


## 冒出来、往上飘、淡掉，然后自己删掉。at 是牌子上边的中点（above = true 时是要悬在上面的那个点）。
func pop_up(text: String, at: Vector2, look: Look, rise: float = 26.0, above: bool = false) -> void:
	set_look(look)
	_tween = Fx.float_up(self, %Text as Label, text, at, rise, _tween, above)
	_tween.tween_callback(queue_free)


## 提示：淡入、停 hold 秒、淡出（不删，下次再用）。at 是上边的中点。
func toast(text: String, at: Vector2, hold: float = 1.6) -> void:
	set_look(Look.TOAST)
	(%Text as Label).text = text
	fit()
	position = Vector2(at.x - size.x * 0.5, at.y)
	visible = true
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 1.0, 0.12).from(0.0)
	_tween.tween_interval(hold)
	_tween.tween_property(self, "modulate:a", 0.0, 0.3)
	_tween.tween_callback(hide)


## 横幅：弹出来（比飘字大、停得久一点），停 hold 秒，往上飘一点淡掉。at 是牌子中心。
func banner(text: String, at: Vector2, look: Look, hold: float = 0.7, peak: float = 1.25) -> void:
	set_look(look)
	(%Text as Label).text = text
	fit()
	position = at - size * 0.5
	pivot_offset = size * 0.5
	scale = Vector2.ONE * 0.5
	modulate.a = 1.0
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "scale", Vector2.ONE * peak, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "scale", Vector2.ONE, 0.16)
	_tween.tween_interval(hold)
	_tween.tween_property(self, "position:y", position.y - 22.0, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.parallel().tween_property(self, "modulate:a", 0.0, 0.4)
	_tween.tween_callback(queue_free)


func text() -> String:
	return (%Text as Label).text
