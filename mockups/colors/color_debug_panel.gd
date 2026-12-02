extends Control
## 色彩 mockup 的调试面板（Ctrl+D；只在 debug 版里有，由 debug/debug_overlay.gd 按画面的 debug_panel_scene() 换上）。
## 三个旋钮：色彩是什么（A 霓虹四色 / B Synthwave 子风格 / C 夜晚时段 / D 不分色彩）、卡片上怎么显示（名字行 / 色条 / 角标 / 光 / 底色）、
## 段上的色彩组合（只有同色 / 只有四色齐 / 两种都算），还有一个“卡片换回原来的色彩”。
## 按钮都在 color_debug_panel.tscn 里摆好，按了调当前画面的 set_identity / set_show / set_combo / reset_colors。

signal closed

@onready var _sets: Array[Button] = [%SetA, %SetB, %SetC, %SetD]
@onready var _shows: Array[Button] = [%ShowLine, %ShowBar, %ShowBadge, %ShowGlow, %ShowFill]
@onready var _combos: Array[Button] = [%ComboSame, %ComboAll, %ComboBoth]


func _ready() -> void:
	for i: int in _sets.size():
		_sets[i].pressed.connect(_call.bind(&"set_identity", i))
	for i: int in _shows.size():
		_shows[i].pressed.connect(_call.bind(&"set_show", i))
	for i: int in _combos.size():
		_combos[i].pressed.connect(_call.bind(&"set_combo", i))
	(%Reset as Button).pressed.connect(_call.bind(&"reset_colors", null))
	(%Close as Button).pressed.connect(closed.emit)


## 打开时：按下的按钮对上现在的样子。
func refresh() -> void:
	var scene: Node = get_tree().current_scene
	if scene == null or not scene.has_method(&"set_identity"):
		return
	for i: int in _sets.size():
		_sets[i].set_pressed_no_signal(i == int(scene.get(&"set_index")))
	for i: int in _shows.size():
		_shows[i].set_pressed_no_signal(i == int(scene.get(&"show_mode")))
	for i: int in _combos.size():
		_combos[i].set_pressed_no_signal(i == int(scene.get(&"combo_mode")))


func _call(method: StringName, value: Variant) -> void:
	var scene: Node = get_tree().current_scene
	if scene and scene.has_method(method):
		if value == null:
			scene.call(method)
		else:
			scene.call(method, value)
	refresh()
