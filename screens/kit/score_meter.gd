class_name ScoreMeter
extends HBoxContainer
## 顶栏右边的大号分数条：左边是总分，右边一条粗的进度条，条上一道“通关线”（到了才算通关）。节点在 score_meter.tscn。
## - 加分：浅色的一截先跳到新的位置，实心的跟着涨过去，分数滚上去、弹一下。
## - 扣分：实心的先缩回来，红的一截亮一下再消掉，分数掉下来、变红、抖一下。
## - 第一次过线：线和条变绿，线上的牌子写“过线”，发 reached（画面放音效、爆金色的粒子）。
## 满格是通关线的 1 / NOTCH_AT 倍（通关线在 72% 的地方，超过多少看得出来）；再多就停在满格。
## 条里的几块按锚点摆（anchor_right = 比例），条变宽变窄跟着变。

signal reached

const NOTCH_AT := 0.72
const RISE := 0.35
const DRAIN := 0.55

@onready var _number: Label = %Number
@onready var _bar: Control = %Bar
@onready var _fill: Panel = %Fill
@onready var _gain: Panel = %Gain
@onready var _drain: Panel = %Drain
@onready var _notch: Panel = %Notch
@onready var _tag: FitPlate = %Tag
@onready var _tag_text: Label = %TagText
@onready var _status: Label = %Status

var target: int = 1
var value: int = 0
## 过线了没有。
var passed: bool = false

var _shown: float = 0.0
var _roll: Tween
var _fill_tween: Tween
var _drain_tween: Tween
var _flash: Tween


func setup(p_target: int) -> void:
	target = maxi(1, p_target)
	reset()


func reset() -> void:
	for t: Tween in [_roll, _fill_tween, _drain_tween, _flash]:
		if t:
			t.kill()
	value = 0
	passed = false
	_shown = 0.0
	_number.text = "0"
	_number.modulate = Color.WHITE
	_number.scale = Vector2.ONE
	_set_right(0.0, _fill)
	_set_right(0.0, _gain)
	_set_right(0.0, _drain)
	_drain.set_anchor(SIDE_LEFT, 0.0, true)
	_drain.offset_left = 0.0
	_drain.modulate.a = 0.0
	_fill.theme_type_variation = &"MeterFill"
	_notch.theme_type_variation = &"MeterNotch"
	_tag.theme_type_variation = &"NotchPlate"
	_tag_text.text = "通关线 %d" % target
	_tag.fit()
	_status_text()


## 分数加上 n（负的是扣分）。
func add(n: int) -> void:
	if n == 0:
		return
	var before: int = value
	value += n
	_roll_number()
	if n > 0:
		_rise_to(frac(value))
		Fx.pop(_number, 1.18, 0.25)
	else:
		_drain_to(frac(before), frac(value))
		_hurt()
	if not passed and value >= target:
		_reach()
	elif passed and value < target:
		_unreach()
	_status_text()


## v 分在条上的比例（0–1）。
func frac(v: float) -> float:
	return clampf(v / (target / NOTCH_AT), 0.0, 1.0)


## 实心那一截的右端（画面坐标）：Clip 送分的金币飞到这里。
func head_global() -> Vector2:
	var rect: Rect2 = _bar.get_global_rect()
	return Vector2(rect.position.x + rect.size.x * _fill.anchor_right, rect.get_center().y)


## 通关线（画面坐标）。
func notch_global() -> Vector2:
	var rect: Rect2 = _bar.get_global_rect()
	return Vector2(rect.position.x + rect.size.x * NOTCH_AT, rect.get_center().y)


func number_text() -> String:
	return _number.text


func status_text() -> String:
	return _status.text


func fill_ratio() -> float:
	return _fill.anchor_right


# ---------------------------------------------------------------- 动画

func _roll_number() -> void:
	if _roll:
		_roll.kill()
	_roll = create_tween()
	_roll.tween_method(_set_number, _shown, float(value), RISE).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _set_number(v: float) -> void:
	_shown = v
	var n: int = roundi(v)
	_number.text = "%d" % n if n >= 0 else "−%d" % -n


func _rise_to(f: float) -> void:
	_set_right(f, _gain)
	if _fill_tween:
		_fill_tween.kill()
	_fill_tween = create_tween()
	_fill_tween.tween_method(_set_right.bind(_fill), _fill.anchor_right, f, RISE).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _drain_to(from: float, to: float) -> void:
	if _fill_tween:
		_fill_tween.kill()
	from = maxf(from, _fill.anchor_right)
	_set_right(to, _fill)
	_set_right(to, _gain)
	if from <= to:
		return
	_drain.set_anchor(SIDE_LEFT, to, true)
	_drain.offset_left = 0.0
	_set_right(from, _drain)
	_drain.modulate.a = 1.0
	if _drain_tween:
		_drain_tween.kill()
	_drain_tween = create_tween()
	_drain_tween.tween_interval(0.15)
	_drain_tween.tween_method(_set_right.bind(_drain), from, to, DRAIN).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_drain_tween.parallel().tween_property(_drain, "modulate:a", 0.0, DRAIN)


## 扣分：分数变红、左右抖一下，再变回来。
func _hurt() -> void:
	if _flash:
		_flash.kill()
	_number.modulate = Color(1.0, 0.4, 0.45)
	_flash = create_tween()
	_flash.tween_property(_number, "modulate", Color.WHITE, 0.6).set_delay(0.2)
	Fx.shake(_number, Fx.SHAKE_SMALL)


func _reach() -> void:
	passed = true
	_fill.theme_type_variation = &"MeterFillFull"
	_notch.theme_type_variation = &"MeterNotchHit"
	_tag.theme_type_variation = &"NotchPlateHit"
	_tag_text.text = "过线 ✓"
	_tag.fit()
	Fx.pop(_tag, 1.4, 0.3)
	Fx.pop(_notch, 1.6, 0.3)
	reached.emit()


func _unreach() -> void:
	passed = false
	_fill.theme_type_variation = &"MeterFill"
	_notch.theme_type_variation = &"MeterNotch"
	_tag.theme_type_variation = &"NotchPlate"
	_tag_text.text = "通关线 %d" % target
	_tag.fit()


func _status_text() -> void:
	if passed:
		_status.text = "过线了，多 %d" % (value - target)
		_status.theme_type_variation = &"MeterStatusGood"
	else:
		_status.text = "离通关线还差 %d" % (target - value)
		_status.theme_type_variation = &"MeterStatus"


## 这一截的右边放在条的 f（0–1）处（左边不动；按锚点摆，偏移归零）。
## 用 set_anchor(…, true)：直接改 anchor_right 属性的话 Godot 会改偏移让它留在原地，就动不起来。
func _set_right(f: float, panel: Control) -> void:
	panel.set_anchor(SIDE_RIGHT, f, true)
	panel.offset_right = 0.0
