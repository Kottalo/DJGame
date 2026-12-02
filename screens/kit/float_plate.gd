class_name FloatPlate
extends FitPlate
## 飘起来的小牌子（“+3”“升调 ×2”“达成 +40”）和画面上方的提示（toast）。大小跟着字（FitPlate），节点在 float_plate.tscn。
## look 选主题里的哪一种牌子和字（样子都在主题里）。

enum Look { SCORE, NOTE, GOOD, BAD, TOAST }

## look → [牌子的主题类型, 字的主题类型]
const LOOKS := {
	Look.SCORE: [&"FloatPlate", &"PlateText"],
	Look.NOTE: [&"NotePlate", &"PlateNote"],
	Look.GOOD: [&"GoodPlate", &"PlateGood"],
	Look.BAD: [&"BadPlate", &"PlateBad"],
	Look.TOAST: [&"Toast", &"ToastText"],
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


func text() -> String:
	return (%Text as Label).text
