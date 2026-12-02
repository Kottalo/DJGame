extends CanvasLayer
## 调试面板的外层（只在 debug 版里有）：默认藏着的调试面板，加上调了速度时右下角的“速度 ×N”。
## 画面上没有入口按钮：Ctrl+D 开关面板，见 debug/debug_tools.gd。面板开着时游戏暂停（这一层自己照常跑）。
## 节点在 debug/debug_overlay.tscn。
## 当前画面有 debug_panel_scene() 方法（比如 mockup）时，Ctrl+D 打开它给的面板（有 closed 信号、refresh() 方法），
## 不打开编排画面的那一个。

const FADE := 0.15

@onready var _default_panel: Control = %DebugPanel
@onready var _speed: PanelContainer = %Speed
@onready var _speed_text: Label = %SpeedText

## 现在用的面板（默认的那个，或者当前画面自己的）。
var _panel: Control
## 当前画面自己的面板，和它是哪个画面给的。
var _scene_panel: Control
var _scene_panel_owner: int = 0
var _tween: Tween
var _speed_tween: Tween
var _open: bool = false


func _ready() -> void:
	_panel = _default_panel
	_default_panel.closed.connect(close)
	_default_panel.visible = false
	_default_panel.modulate.a = 0.0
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
	_panel = _pick_panel()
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


## 这次打开哪个面板：当前画面给了自己的就用它（同一个画面只做一次），不然用默认的。
func _pick_panel() -> Control:
	var scene: Node = get_tree().current_scene
	if scene == null or not scene.has_method(&"debug_panel_scene"):
		return _default_panel
	if scene.get_instance_id() != _scene_panel_owner or not is_instance_valid(_scene_panel):
		if is_instance_valid(_scene_panel):
			_scene_panel.queue_free()
		_scene_panel = (scene.call(&"debug_panel_scene") as PackedScene).instantiate()
		_scene_panel.visible = false
		_scene_panel.modulate.a = 0.0
		_default_panel.get_parent().add_child(_scene_panel)
		_scene_panel.connect(&"closed", close)
		_scene_panel_owner = scene.get_instance_id()
	return _scene_panel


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
