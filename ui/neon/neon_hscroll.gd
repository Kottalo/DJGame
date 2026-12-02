class_name NeonHScroll
extends ScrollContainer
## 横着滚的框（霓虹 mockup 下面的 Clip 栏）。和 KitScroll 一样的做法，换成横的：
## - 滚轮（上下或左右）平滑地左右滚，每格 WHEEL_STEP 像素；拖滚动条照常。滚动条的样子在主题（HScrollBar）。
## - 左右边缘渐隐：左边还有内容时显示 left_fade，右边还有时显示 right_fade（两张渐变图放在场景里，和本节点同级）。

const WHEEL_STEP := 160.0
const FADE_PX := 40.0

@export var left_fade: CanvasItem
@export var right_fade: CanvasItem

var _target: float = 0.0
var _tween: Tween


func _ready() -> void:
	var bar: HScrollBar = get_h_scroll_bar()
	bar.value_changed.connect(_update_fades.unbind(1))
	bar.changed.connect(_update_fades)
	resized.connect(_update_fades)
	_update_fades.call_deferred()


func _gui_input(event: InputEvent) -> void:
	var mb: InputEventMouseButton = event as InputEventMouseButton
	if mb == null or not mb.pressed:
		return
	var dir: float = 0.0
	if mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_LEFT]:
		dir = -1.0
	elif mb.button_index in [MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_RIGHT]:
		dir = 1.0
	if dir == 0.0 or max_scroll() <= 0.0:
		return
	accept_event()
	scroll_by(dir * WHEEL_STEP * maxf(mb.factor, 1.0))


func max_scroll() -> float:
	var bar: HScrollBar = get_h_scroll_bar()
	return maxf(0.0, bar.max_value - bar.page)


## 停下滚轮的平滑滚动（中键拖着滚的时候，DragScroll 叫）。
func stop_smooth() -> void:
	if _tween and _tween.is_valid():
		_tween.kill()


func scroll_by(amount: float) -> void:
	if not (_tween and _tween.is_valid()):
		_target = float(scroll_horizontal)
	_target = clampf(_target + amount, 0.0, max_scroll())
	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "scroll_horizontal", roundi(_target), 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _update_fades() -> void:
	var value: float = get_h_scroll_bar().value
	if left_fade:
		left_fade.modulate.a = clampf(value / FADE_PX, 0.0, 1.0)
	if right_fade:
		right_fade.modulate.a = clampf((max_scroll() - value) / FADE_PX, 0.0, 1.0)
