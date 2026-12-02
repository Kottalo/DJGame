class_name DragScroll
extends Node
## 按住鼠标中键拖着滚，所有的 ScrollContainer 都行（Game 里放一个，暂停时照常）：
## - 中键在一个还有地方滚的 ScrollContainer 上按下（鼠标下面的控件往上找，第一个能滚的），之后内容跟着手走，像抓着内容拖。
##   只能横着滚的只跟横向，只能竖着滚的只跟竖向。
## - 松手以后按松手前的速度再滑一段，摩擦慢慢停下来；碰到头、或者又按了鼠标就停。
## - 拖的时候鼠标是抓手。滚轮还是各自的滚动框管（KitScroll、NeonHScroll 平滑滚）。

## 松手以后速度每秒衰减到 e^-FRICTION。
const FRICTION := 6.0
## 低于这个速度（像素 / 秒）就停。
const MIN_SPEED := 30.0
const MAX_SPEED := 7000.0
## 速度估计的平滑（每次新的速度占多少）。
const SPEED_SMOOTH := 0.4
## 松手前停了这么久没动：不滑。
const STILL_SEC := 0.08

var _held: ScrollContainer = null
var _coast: ScrollContainer = null
var _pos := Vector2.ZERO
var _velocity := Vector2.ZERO
var _last_us: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)


func _input(event: InputEvent) -> void:
	var mb: InputEventMouseButton = event as InputEventMouseButton
	if mb:
		if mb.pressed:
			_stop_coast()
		if mb.button_index != MOUSE_BUTTON_MIDDLE:
			return
		if mb.pressed:
			var s: ScrollContainer = scroll_under(get_viewport().gui_get_hovered_control())
			if s:
				_grab(s)
				get_viewport().set_input_as_handled()
		elif _held:
			_release()
			get_viewport().set_input_as_handled()
		return
	var mm: InputEventMouseMotion = event as InputEventMouseMotion
	if mm == null or _held == null:
		return
	if not is_instance_valid(_held):
		_held = null
		return
	var now: int = Time.get_ticks_usec()
	var dt: float = maxf((now - _last_us) / 1000000.0, 0.001)
	_last_us = now
	var step: Vector2 = -mm.relative * axes(_held)
	_move(_held, step)
	_velocity = _velocity.lerp((step / dt).limit_length(MAX_SPEED), SPEED_SMOOTH)


func _process(delta: float) -> void:
	if not is_instance_valid(_coast):
		_stop_coast()
		return
	var before: Vector2 = _pos
	_move(_coast, _velocity * delta)
	_velocity *= exp(-FRICTION * delta)
	if _velocity.length() < MIN_SPEED or _pos.distance_to(before) < 0.01:
		_stop_coast()


## 鼠标下面的控件往上找，第一个还有地方滚的 ScrollContainer。
static func scroll_under(c: Control) -> ScrollContainer:
	while c != null:
		if c is ScrollContainer and axes(c as ScrollContainer) != Vector2.ZERO:
			return c as ScrollContainer
		c = c.get_parent_control()
	return null


## 这个滚动框哪个方向能滚（能滚的是 1）。
static func axes(s: ScrollContainer) -> Vector2:
	var h: bool = s.horizontal_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED and _room(s.get_h_scroll_bar()) > 0.0
	var v: bool = s.vertical_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED and _room(s.get_v_scroll_bar()) > 0.0
	return Vector2(1.0 if h else 0.0, 1.0 if v else 0.0)


## 正在拖着的、松手以后在滑的（自测用）。
func dragging() -> ScrollContainer:
	return _held


func coasting() -> ScrollContainer:
	return _coast


static func _room(bar: ScrollBar) -> float:
	return maxf(0.0, bar.max_value - bar.page)


func _grab(s: ScrollContainer) -> void:
	_stop_coast()
	if s.has_method("stop_smooth"):
		s.stop_smooth()
	_held = s
	_pos = Vector2(s.scroll_horizontal, s.scroll_vertical)
	_velocity = Vector2.ZERO
	_last_us = Time.get_ticks_usec()
	Input.set_default_cursor_shape(Input.CURSOR_DRAG)


func _release() -> void:
	var s: ScrollContainer = _held
	_held = null
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	var still: bool = (Time.get_ticks_usec() - _last_us) / 1000000.0 > STILL_SEC
	if is_instance_valid(s) and not still and _velocity.length() >= MIN_SPEED:
		_coast = s
		set_process(true)


func _stop_coast() -> void:
	_coast = null
	set_process(false)


func _move(s: ScrollContainer, step: Vector2) -> void:
	var top := Vector2(_room(s.get_h_scroll_bar()), _room(s.get_v_scroll_bar()))
	_pos = (_pos + step).clamp(Vector2.ZERO, top)
	s.scroll_horizontal = roundi(_pos.x)
	s.scroll_vertical = roundi(_pos.y)
