extends CanvasLayer
## 调试面板的外层（只在 debug 版里有）：默认藏着的调试面板，加上调了速度时右下角的“速度 ×N”。
## 画面上没有入口按钮：Ctrl+D 开关面板，见 debug/debug_tools.gd。面板开着时游戏暂停（这一层自己照常跑）。
## 节点在 debug/debug_overlay.tscn。

const FADE := 0.15

@onready var _panel: Control = %DebugPanel
@onready var _speed: PanelContainer = %Speed
@onready var _speed_text: Label = %SpeedText

var _tween: Tween
var _speed_tween: Tween
var _open: bool = false


func _ready() -> void:
	_panel.closed.connect(close)
	_panel.visible = false
	_panel.modulate.a = 0.0
	_speed.visible = false


func is_open() -> bool:
	return _open


func toggle() -> void:
	if is_open():
		close()
	else:
		open()


func open() -> void:
	if is_open():
		return
	_open = true
	get_tree().paused = true
	_panel.refresh()
	_panel.visible = true
	_fade_to(1.0)


func close() -> void:
	if not is_open():
		return
	_open = false
	get_tree().paused = false
	_fade_to(0.0).tween_callback(_panel.hide)


func panel() -> Control:
	return _panel


func speed_shown() -> bool:
	return _speed.visible and _speed.modulate.a > 0.01


func speed_text() -> String:
	return _speed_text.text


## 调了速度时右下角一直挂着“速度 ×N”，换速度时弹一下；回到正常速度就收起。
func show_speed(speed: float) -> void:
	if _speed_tween:
		_speed_tween.kill()
	if is_equal_approx(speed, 1.0):
		_speed_tween = create_tween()
		_speed_tween.tween_property(_speed, "modulate:a", 0.0, 0.2)
		_speed_tween.tween_callback(_speed.hide)
		return
	_speed_text.text = "速度 ×%s" % str(snappedf(speed, 0.1)).trim_suffix(".0")
	_speed.visible = true
	_speed.pivot_offset = _speed.get_combined_minimum_size() / 2.0
	_speed_tween = create_tween().set_parallel()
	_speed_tween.tween_property(_speed, "modulate:a", 1.0, 0.12)
	_speed_tween.tween_property(_speed, "scale", Vector2.ONE, 0.25).from(Vector2.ONE * 1.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _fade_to(alpha: float) -> Tween:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_panel, "modulate:a", alpha, FADE)
	return _tween
