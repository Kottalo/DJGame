extends Node
## 调试工具（只在 debug 版里有）。Game 在 debug 版里载入它（Game.debug_enabled()），release 导出不带 debug/ 文件夹。
## - Ctrl+D 打开 / 关上调试面板（画面上没有按钮）：切还没定的规则、目标分、演奏速度，摆示例编排、清空轨道。
##   面板开着时游戏暂停，Esc 也能关。Ctrl+D 是 InputMap 的动作 "debug_panel"（在 _ready 里加，只有 debug 版有）。
## - 演奏速度：Alt+1 ×2、Alt+2 ×4、Alt+3 ×8，再按一次同一个键（或 Alt+0）回到正常速度。右下角挂着“速度 ×N”。
## - 命令行带 "-- --check [名字]"：画面载入后跑 debug/checks/<名字>_check.gd（不写名字就是当前画面的文件名），
##   跑完退出（无窗口自测），有没过的退出码 1。
## - 命令行带 "-- --shot <png>"：画面载入后截一张 1920×1080 的图存到 <png>（相对项目根目录或绝对路径），然后退出。
##   要真的渲染，所以不能 --headless；**只通过 tools/offscreen.py 跑**（开在看不见的桌面上，用户的屏幕上不弹窗）。
##   可以再带：--shot-do "方法=值;方法=值"（截图前调当前画面的方法，值按 str_to_var 读；调试面板的方法写成 panel.方法）、
##   --shot-hover "x,y"（鼠标停在这一点，只发给游戏自己）、--shot-wait 秒（默认 0.6）、
##   --shot-size 宽x高（不按 1920×1080，按这个窗口大小渲染：看小屏幕上实际的样子，比如 1232x693）。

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
	var shot_at: int = args.find("--shot")
	if shot_at >= 0 and shot_at + 1 < args.size():
		_run_shot.call_deferred(args[shot_at + 1], args)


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


## 命令行参数里 name 后面的那个值（没有返回 fallback）。
func _arg(args: PackedStringArray, arg_name: String, fallback: String = "") -> String:
	var at: int = args.find(arg_name)
	return args[at + 1] if at >= 0 and at + 1 < args.size() else fallback


func _run_shot(path: String, args: PackedStringArray) -> void:
	var root: Window = get_tree().root
	var native: PackedStringArray = _arg(args, "--shot-size").split("x", false)
	if native.size() == 2:
		# 按这个窗口大小渲染（和玩的时候一样拉伸）：看小屏幕上实际的样子
		root.mode = Window.MODE_WINDOWED
		root.size = Vector2i(int(native[0]), int(native[1]))
	else:
		# 按设计尺寸渲染（1920×1080），不管窗口多大
		root.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	for i: int in 4:
		await get_tree().process_frame
	var scene: Node = get_tree().current_scene
	for step: String in _arg(args, "--shot-do").split(";", false):
		var pair: PackedStringArray = step.split("=", true, 1)
		var method: String = pair[0].strip_edges()
		var target: Object = scene
		if method.begins_with("panel."):
			method = method.trim_prefix("panel.")
			target = overlay
		if not target.has_method(method):
			push_error("[截图] 没有这个方法：%s" % pair[0])
			continue
		if pair.size() > 1:
			target.call(method, str_to_var(pair[1]))
		else:
			target.call(method)
	var hover: PackedStringArray = _arg(args, "--shot-hover").split(",", false)
	if hover.size() == 2:
		var motion := InputEventMouseMotion.new()
		motion.position = Vector2(float(hover[0]), float(hover[1]))
		motion.global_position = motion.position
		root.push_input(motion, true)
	await get_tree().create_timer(float(_arg(args, "--shot-wait", "0.6")), true, false, true).timeout
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	var file: String = path if path.is_absolute_path() else ProjectSettings.globalize_path("res://").path_join(path)
	DirAccess.make_dir_recursive_absolute(file.get_base_dir())
	# 存在项目里的话，放一个 .gdignore：Godot 不把截图当素材导入
	var mark: String = file.get_base_dir().path_join(".gdignore")
	if file.begins_with(ProjectSettings.globalize_path("res://")) and not FileAccess.file_exists(mark):
		FileAccess.open(mark, FileAccess.WRITE)
	var err: Error = image.save_png(file)
	print("[截图] %s %s%s" % [file, image.get_size(), "" if err == OK else "（存不了：%d）" % err])
	get_tree().quit(0 if err == OK else 1)
