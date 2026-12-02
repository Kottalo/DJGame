extends Node
## 调试工具（只在 debug 版里有）。Game 在 debug 版里载入它（Game.debug_enabled()），release 导出不带 debug/ 文件夹。
## - Ctrl+D 打开 / 关上调试面板（画面上没有按钮）：切还没定的规则、目标分、演奏速度，摆示例编排、清空轨道。
##   面板开着时游戏暂停，Esc 也能关。Ctrl+D 是 InputMap 的动作 "debug_panel"（在 _ready 里加，只有 debug 版有）。
## - 演奏速度：Alt+1 ×2、Alt+2 ×4、Alt+3 ×8，再按一次同一个键（或 Alt+0）回到正常速度。右下角挂着“速度 ×N”。
## - 命令行带 "-- --check [名字]"：画面载入后跑 debug/checks/<名字>_check.gd（不写名字就是当前画面的文件名），
##   跑完退出（无窗口自测），有没过的退出码 1。

const OVERLAY := preload("res://debug/debug_overlay.tscn")
## 开关调试面板的动作（用户的规矩：Ctrl+D，绑成 InputMap 的动作，不写死按键）。只在 debug 版里有，所以在这里加。
const PANEL_ACTION := &"debug_panel"
## 速度键（和 Alt 一起按）→ 速度。
const SPEEDS := {KEY_1: 2.0, KEY_2: 4.0, KEY_3: 8.0, KEY_0: 1.0}

var overlay: CanvasLayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not InputMap.has_action(PANEL_ACTION):
		InputMap.add_action(PANEL_ACTION)
		var ctrl_d := InputEventKey.new()
		ctrl_d.keycode = KEY_D
		ctrl_d.ctrl_pressed = true
		InputMap.action_add_event(PANEL_ACTION, ctrl_d)
	overlay = OVERLAY.instantiate()
	add_child(overlay)
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var at: int = args.find("--check")
	if at >= 0:
		var check_name: String = args[at + 1] if at + 1 < args.size() and not args[at + 1].begins_with("--") else ""
		_run_check.call_deferred(check_name)


func _input(event: InputEvent) -> void:
	# 修饰键要一模一样（Ctrl+Alt+D 不算）
	if event.is_action_pressed(PANEL_ACTION, false, true):
		overlay.toggle()
		get_viewport().set_input_as_handled()
		return
	var key: InputEventKey = event as InputEventKey
	if key and key.pressed and not key.echo and key.alt_pressed and not key.ctrl_pressed and SPEEDS.has(key.keycode):
		var target: float = SPEEDS[key.keycode]
		set_speed(1.0 if is_equal_approx(Game.speed, target) else target)
		get_viewport().set_input_as_handled()
		return
	if overlay.is_open() and event.is_action_pressed("ui_cancel"):
		overlay.close()
		get_viewport().set_input_as_handled()


## 演奏速度（debug 版才有）：声音、Tween、计时一起变快。
func set_speed(speed: float) -> void:
	Game.set_speed(speed)
	overlay.show_speed(speed)
	print("[调试] 速度 ×%s" % str(speed))


func _run_check(check_name: String) -> void:
	await get_tree().process_frame
	var scene: Node = get_tree().current_scene
	var id: String = check_name if check_name != "" else scene.scene_file_path.get_file().get_basename()
	var path: String = "res://debug/checks/%s_check.gd" % id
	if not ResourceLoader.exists(path):
		push_error("[自测] 没有这个自测：%s" % path)
		get_tree().quit(1)
		return
	# 自测脚本编不过：报错退出（不然会停在这里，命令一直挂着）
	var script: GDScript = load(path) as GDScript
	if script == null or not script.can_instantiate():
		push_error("[自测] 自测脚本编不过：%s" % path)
		get_tree().quit(1)
		return
	var check: Node = script.new()
	check.name = "Check"
	add_child(check)
	await check.run(scene)
	get_tree().quit(1 if check.failed > 0 else 0)
