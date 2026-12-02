class_name KitScroll
extends ScrollContainer
## 滚动框：滚动条的样子在主题里（VScrollBar：轨道、滑块、悬停、按下）。这里只管行为：
## - 滚轮平滑滚动（每格 WHEEL_STEP 像素，缓动过去），拖滚动条照常。
## - 上下边缘渐隐：上面还有内容时显示 top_fade，下面还有内容时显示 bottom_fade（两张渐变图放在场景里，和本节点同级）。
## （从 CapitalHero 抄来的同一个做法。）

const WHEEL_STEP := 90.0
const FADE_PX := 40.0

@export var top_fade: CanvasItem
@export var bottom_fade: CanvasItem

var _target: float = 0.0
var _tween: Tween


func _ready() -> void:
	var bar: VScrollBar = get_v_scroll_bar()
	bar.value_changed.connect(_on_scrolled)
	bar.changed.connect(_update_fades)
	resized.connect(_update_fades)
	_update_fades.call_deferred()


func _gui_input(event: InputEvent) -> void:
	var mb: InputEventMouseButton = event as InputEventMouseButton
	if mb == null or not mb.pressed:
		return
	var dir: float = 0.0
	if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
		dir = -1.0
	elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		dir = 1.0
	if dir == 0.0 or max_scroll() <= 0.0:
		return
	accept_event()
	scroll_by(dir * WHEEL_STEP * maxf(mb.factor, 1.0))


func max_scroll() -> float:
	var bar: VScrollBar = get_v_scroll_bar()
	return maxf(0.0, bar.max_value - bar.page)


## 停下滚轮的平滑滚动（中键拖着滚的时候，DragScroll 叫）。
func stop_smooth() -> void:
	if _tween and _tween.is_valid():
		_tween.kill()


func scroll_by(amount: float) -> void:
	if not (_tween and _tween.is_valid()):
		_target = float(scroll_vertical)
	_target = clampf(_target + amount, 0.0, max_scroll())
	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "scroll_vertical", roundi(_target), 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _on_scrolled(_value: float) -> void:
	_update_fades()


func _update_fades() -> void:
	var value: float = get_v_scroll_bar().value
	if top_fade:
		top_fade.modulate.a = clampf(value / FADE_PX, 0.0, 1.0)
	if bottom_fade:
		bottom_fade.modulate.a = clampf((max_scroll() - value) / FADE_PX, 0.0, 1.0)
