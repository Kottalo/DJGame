class_name TipLayer
extends CanvasLayer
## 全局 tooltip 层（Game 的子节点，暂停时照常跑）：鼠标停在有 tooltip_text 的控件上，tooltip 画在这里。
## 不用 Godot 自带的：自带的 tooltip 是嵌入的小窗口，先按 1920×1080 画成一张图再整张缩放，屏幕不是 1920×1080 时字会糊。
## 这一层画在主画面里，和别的字一样清楚。自带的靠项目设置 gui/timers/tooltip_delay_sec 设得很大关掉。
## - 内容：控件有 _make_custom_tooltip 就用它造的（比如轨道上的 Clip 给一张卡片），没有就用 KitTooltip.make(tooltip_text)。
##   外框是 %Frame（主题里的 TooltipPanel）。
## - 鼠标在一个控件上停住 DELAY 秒才出来，淡入、往上浮一点；换了控件、按下鼠标、拖东西时收起。内容变了当场换。
## - 放在鼠标右下方，放不下就翻到左边 / 上边，不出屏幕。
## - 固定位置的 tooltip：控件有 _tooltip_anchor()（返回一块全局的矩形，一般是它自己）的，tooltip 不跟着鼠标，贴在这块矩形旁边。
##   先放在 _tooltip_side() 那边（没有这个方法就是下面），放不下就换到对面，再不行换左右；沿着那条边对齐矩形的中间，
##   碰到屏幕边就挪回来（place_beside）。出来的时候从矩形那边滑出来。
##   这种 tooltip 的内容自己画框（%Frame 不画）；内容有 set_side(side, along) 的，每次摆好都告诉它放在哪边、
##   矩形的中间在它的哪一点（画指向牌的小箭头用）；内容有 tip_overhang() 的（箭头尖外面还空着多少），
##   tooltip 往矩形那边挪这么多，箭头尖正好碰到矩形的边（POINTER_TOUCH），看起来是连着的。

enum Side { BOTTOM, TOP, RIGHT, LEFT }

const DELAY := 0.45
const OFFSET := Vector2(16, 22)
const MARGIN := 8.0
const FADE := 0.12
const RISE := 6.0
## 固定位置的 tooltip 和矩形之间留多少（内容自己留了画箭头的地方，这里只再留一点）。
const ANCHOR_GAP := 2.0
## 有箭头的：箭头尖压进矩形多少（0 是正好碰到边；压进 1 像素，和描边连上）。
const POINTER_TOUCH := 1.0
## 每一边：tooltip 在矩形的哪个方向。
const SIDE_DIR: Array[Vector2] = [Vector2.DOWN, Vector2.UP, Vector2.RIGHT, Vector2.LEFT]

@onready var _frame: PanelContainer = %Frame

var _bare := StyleBoxEmpty.new()
var _side: int = Side.BOTTOM

var _target: Control = null
var _text: String = ""
var _mouse := Vector2(-1, -1)
var _anchor := Vector2.ZERO
var _rest_from: int = 0
var _content: Control = null
var _rise: float = 0.0
var _fade: Tween


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var p: Vector2 = (event as InputEventMouseMotion).position
		if not showing() and p.distance_squared_to(_mouse) > 0.25:
			_rest_from = Time.get_ticks_msec()
		_mouse = p
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		hide_tip()
		_rest_from = Time.get_ticks_msec()


func _process(_delta: float) -> void:
	var vp: Viewport = get_viewport()
	var target: Control = null
	if not vp.gui_is_dragging():
		target = _find_target(vp.gui_get_hovered_control())
	if target != _target:
		_target = target
		_rest_from = Time.get_ticks_msec()
		hide_tip()
	if _target == null:
		return
	var text: String = _target.get_tooltip(_target.get_global_transform().affine_inverse() * _mouse)
	if text == "":
		hide_tip()
		return
	if showing():
		if text != _text:
			_build(text)
		_place()
	elif Time.get_ticks_msec() - _rest_from >= DELAY * 1000.0:
		_show(text)


## 鼠标下面的控件往上找，第一个有 tooltip 的。tooltip 层自己的不算。
func _find_target(c: Control) -> Control:
	while c != null:
		if _frame.is_ancestor_of(c):
			return null
		if c.tooltip_text != "":
			return c
		if c.top_level:
			return null
		c = c.get_parent_control()
	return null


func _show(text: String) -> void:
	_build(text)
	_anchor = _mouse
	_frame.visible = true
	_frame.modulate.a = 0.0
	_rise = RISE
	_place()
	if _fade:
		_fade.kill()
	_fade = create_tween().set_parallel().set_ignore_time_scale()
	_fade.tween_property(_frame, "modulate:a", 1.0, FADE)
	_fade.tween_property(self, "_rise", 0.0, FADE * 1.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _build(text: String) -> void:
	if _content:
		_content.queue_free()
	_content = null
	var made: Object = _target._make_custom_tooltip(text) if _target.has_method("_make_custom_tooltip") else null
	_content = made as Control if made is Control else KitTooltip.make(text)
	if anchored():
		_frame.add_theme_stylebox_override(&"panel", _bare)
	else:
		_frame.remove_theme_stylebox_override(&"panel")
	_frame.add_child(_content)
	_text = text


## 现在的 tooltip 是不是固定位置的（贴在控件旁边）。
func anchored() -> bool:
	return _target != null and _target.has_method("_tooltip_anchor")


## 固定位置的 tooltip 放在了哪边（Side）。
func side() -> int:
	return _side


## 框跟着内容缩放（折行的字要排过一次才知道多高，所以每帧都对一次），放在鼠标右下方，放不下就翻过去。
## 固定位置的贴在控件旁边（_place_beside）。
func _place() -> void:
	if anchored():
		_place_beside()
		return
	_frame.reset_size()
	var size: Vector2 = _frame.size
	var screen: Vector2 = get_viewport().get_visible_rect().size
	var pos: Vector2 = _anchor + OFFSET
	if pos.x + size.x > screen.x - MARGIN:
		pos.x = _anchor.x - size.x - MARGIN
	if pos.y + size.y > screen.y - MARGIN:
		pos.y = _anchor.y - size.y - MARGIN
	pos = pos.clamp(Vector2(MARGIN, MARGIN), (screen - size - Vector2(MARGIN, MARGIN)).max(Vector2(MARGIN, MARGIN)))
	_frame.position = (pos + Vector2(0.0, _rise)).round()


func _place_beside() -> void:
	_frame.reset_size()
	var anchor: Rect2 = _target._tooltip_anchor()
	var prefer: int = _target._tooltip_side() if _target.has_method("_tooltip_side") else Side.BOTTOM
	var gap: float = ANCHOR_GAP
	if _content.has_method("tip_overhang"):
		gap = -_content.tip_overhang() - POINTER_TOUCH
	var spot: Dictionary = place_beside(anchor, _frame.size, get_viewport().get_visible_rect().size, prefer, gap, MARGIN)
	_side = spot.side
	var pos: Vector2 = spot.pos
	_frame.position = (pos - SIDE_DIR[_side] * _rise).round()
	if _content.has_method("set_side"):
		var center: Vector2 = anchor.get_center() - pos
		_content.set_side(_side, center.x if _side <= Side.TOP else center.y)


## 一块大小为 size 的框贴在 anchor 旁边放哪：先试 prefer 那边，再对面，再另外两边，第一个整块放得进屏幕（留 margin）的就用它；
## 沿着那条边对齐 anchor 的中间，碰到屏幕边挪回来。哪边都放不下就放 prefer 那边、整块挪进屏幕。
## 返回 {"pos": 左上角, "side": Side}。
static func place_beside(anchor: Rect2, size: Vector2, screen: Vector2, prefer: int, gap: float, margin: float) -> Dictionary:
	var order: Array[int] = [prefer, prefer ^ 1, Side.BOTTOM, Side.TOP, Side.RIGHT, Side.LEFT]
	var lo := Vector2(margin, margin)
	var hi: Vector2 = (screen - size - lo).max(lo)
	for side: int in order:
		var pos: Vector2 = _beside(anchor, size, side, gap)
		if side <= Side.TOP:
			pos.x = clampf(pos.x, lo.x, hi.x)
		else:
			pos.y = clampf(pos.y, lo.y, hi.y)
		if pos.x >= lo.x - 0.01 and pos.y >= lo.y - 0.01 and pos.x <= hi.x + 0.01 and pos.y <= hi.y + 0.01:
			return {"pos": pos, "side": side}
	return {"pos": _beside(anchor, size, prefer, gap).clamp(lo, hi), "side": prefer}


static func _beside(anchor: Rect2, size: Vector2, side: int, gap: float) -> Vector2:
	var c: Vector2 = anchor.get_center()
	match side:
		Side.TOP:
			return Vector2(c.x - size.x * 0.5, anchor.position.y - gap - size.y)
		Side.RIGHT:
			return Vector2(anchor.end.x + gap, c.y - size.y * 0.5)
		Side.LEFT:
			return Vector2(anchor.position.x - gap - size.x, c.y - size.y * 0.5)
	return Vector2(c.x - size.x * 0.5, anchor.end.y + gap)


func hide_tip() -> void:
	if _fade:
		_fade.kill()
		_fade = null
	_frame.visible = false
	if _content:
		_content.queue_free()
		_content = null
	_text = ""


func showing() -> bool:
	return _frame.visible


## 自测用：现在的框和显示的内容。
func frame() -> PanelContainer:
	return _frame


func shown_text() -> String:
	return _text
