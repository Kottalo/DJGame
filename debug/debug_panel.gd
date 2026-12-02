extends Control
## 调试面板（只在 debug 版里有，Ctrl+D 打开）。节点在 debug/debug_panel.tscn，按钮都在场景里摆好。
## - 还没定的规则：唱片箱的 Clip 一场只能放一次 ⇄ 随便放几次（FL 模式）；编排时显示 / 不显示组合；第 1 场的目标分。
## - 演奏速度 ×1 / ×2 / ×4 / ×8（也可以 Alt+1/2/3）。
## - 编排：摆一套示例编排、清空轨道（调当前画面的 demo / clear_tracks；按了就关上面板）。

signal closed

## 目标分按钮 → 分数。
@onready var _targets: Dictionary = {200: %Target200, 250: %Target250, 300: %Target300, 400: %Target400}
## 速度按钮 → 速度。
@onready var _speeds: Dictionary = {1.0: %Speed1, 2.0: %Speed2, 4.0: %Speed4, 8.0: %Speed8}


func _ready() -> void:
	(%OneUse as Button).pressed.connect(Game.set_one_use.bind(true))
	(%Reuse as Button).pressed.connect(Game.set_one_use.bind(false))
	(%PreviewOff as Button).pressed.connect(Game.set_preview_combos.bind(false))
	(%PreviewOn as Button).pressed.connect(Game.set_preview_combos.bind(true))
	for value: int in _targets:
		(_targets[value] as Button).pressed.connect(Game.set_target.bind(value))
	for value: float in _speeds:
		(_speeds[value] as Button).pressed.connect(_set_speed.bind(value))
	(%Demo as Button).pressed.connect(_scene_call.bind("demo"))
	(%Clear as Button).pressed.connect(_scene_call.bind("clear_tracks"))
	(%Close as Button).pressed.connect(closed.emit)
	Game.options_changed.connect(refresh)


## 打开时、规则变了：按下的按钮对上现在的设置。
func refresh() -> void:
	(%OneUse as Button).set_pressed_no_signal(Game.one_use)
	(%Reuse as Button).set_pressed_no_signal(not Game.one_use)
	(%PreviewOff as Button).set_pressed_no_signal(not Game.preview_combos)
	(%PreviewOn as Button).set_pressed_no_signal(Game.preview_combos)
	var target: int = Game.level.target if Game.level else 0
	for value: int in _targets:
		(_targets[value] as Button).set_pressed_no_signal(value == target)
	for value: float in _speeds:
		(_speeds[value] as Button).set_pressed_no_signal(is_equal_approx(value, Game.speed))
	(%TargetCaption as Label).text = "%s目标分" % (Game.level.title if Game.level else "")


func _set_speed(value: float) -> void:
	var tools: Node = get_node_or_null("/root/DebugTools")
	if tools:
		tools.set_speed(value)
	else:
		Game.set_speed(value)


func _scene_call(method: String) -> void:
	var scene: Node = get_tree().current_scene
	closed.emit()
	if scene and scene.has_method(method):
		scene.call(method)
