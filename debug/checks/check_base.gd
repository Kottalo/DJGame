extends Node
## 无窗口自测共用的底子（只在 debug 版里有）。各个 <名字>_check.gd 都 extends 这个文件
## （按路径写：extends "res://debug/checks/check_base.gd"。debug/ 不进 release，所以不起 class_name）。
## - 模拟鼠标 / 键盘：只用 Viewport.push_input 发给游戏自己，不发到系统、不动真的鼠标。
## - 记结果：ok(条件, 说明) 记一条，最后 summary() 打印“通过 N 条，没过 M 条”；debug_tools 按 failed 给退出码。
## 量框、读字这些不带状态的小工具在 check_util.gd（这里的 U）。（从 CapitalHero 的同名文件改的。）

const U := preload("res://debug/checks/check_util.gd")

var passed: int = 0
var failed: int = 0
## 上一次发的鼠标位置（挪鼠标时算 relative：Godot 按 relative 累计判断“拖起来了没有”）。
var _last_mouse := Vector2.ZERO


# ---------- 记结果 ----------

func ok(cond: bool, what: String) -> bool:
	if cond:
		passed += 1
		print("  ✓ ", what)
	else:
		failed += 1
		print("  ✗ ", what)
	return cond


func summary(title: String) -> void:
	print("[自测] %s：通过 %d 条，没过 %d 条" % [title, passed, failed])


# ---------- 鼠标、键盘 ----------

## 鼠标挪到 pos（画面坐标：1920×1080 里的点）。buttons：拖的时候按着哪些键。不等帧。
func _move(pos: Vector2, buttons: int = 0) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = pos
	ev.global_position = pos
	ev.relative = pos - _last_mouse
	ev.screen_relative = pos - _last_mouse
	ev.button_mask = buttons
	_last_mouse = pos
	get_viewport().push_input(ev, true)


## 鼠标挪到 pos，再等两帧（悬停的反应要到下一帧才看得到）。
func _hover(pos: Vector2) -> void:
	_move(pos)
	await get_tree().process_frame
	await get_tree().process_frame


func _button(pos: Vector2, button: MouseButton, pressed: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	ev.pressed = pressed
	ev.position = pos
	ev.global_position = pos
	var masks: Dictionary = {MOUSE_BUTTON_LEFT: MOUSE_BUTTON_MASK_LEFT, MOUSE_BUTTON_RIGHT: MOUSE_BUTTON_MASK_RIGHT,
		MOUSE_BUTTON_MIDDLE: MOUSE_BUTTON_MASK_MIDDLE}
	ev.button_mask = int(masks.get(button, 0)) if pressed else 0
	get_viewport().push_input(ev, true)


## 先把鼠标挪到 pos 再点一下左键（按下、松开）。
func _click_at(pos: Vector2) -> void:
	_move(pos)
	_button(pos, MOUSE_BUTTON_LEFT, true)
	_button(pos, MOUSE_BUTTON_LEFT, false)


## 点一个控件的正中。
func _press(c: Control) -> void:
	_click_at(c.get_global_rect().get_center())


func _right_click_at(pos: Vector2) -> void:
	_move(pos)
	_button(pos, MOUSE_BUTTON_RIGHT, true)
	_button(pos, MOUSE_BUTTON_RIGHT, false)
	await get_tree().process_frame
	await get_tree().process_frame


## 按着左键从 from 拖到 to（一步一步挪过去，每步等一帧），在 to 松开，再等一帧。
func _drag(from: Vector2, to: Vector2, steps: int = 8) -> void:
	await _drag_hold(from, to, steps)
	await _release(to)


## 按着左键从 from 拖到 to，不松开（拖到半路要看落点框时用；看完 _release）。
func _drag_hold(from: Vector2, to: Vector2, steps: int = 8) -> void:
	_move(from)
	await get_tree().process_frame
	_button(from, MOUSE_BUTTON_LEFT, true)
	await get_tree().process_frame
	for i: int in range(1, steps + 1):
		_move(from.lerp(to, float(i) / steps), MOUSE_BUTTON_MASK_LEFT)
		await get_tree().process_frame


func _release(at: Vector2) -> void:
	_button(at, MOUSE_BUTTON_LEFT, false)
	await get_tree().process_frame
	await get_tree().process_frame


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame


## 按一个键（按下、松开）。
func _key(code: Key, ctrl: bool = false, alt: bool = false) -> void:
	for pressed: bool in [true, false]:
		var key := InputEventKey.new()
		key.keycode = code
		key.physical_keycode = code
		key.ctrl_pressed = ctrl
		key.alt_pressed = alt
		key.pressed = pressed
		get_viewport().push_input(key)


# ---------- 等 ----------

## 等 seconds 秒（跟着 Engine.time_scale）。
func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


## 等到 cond 成立，最多等 limit 秒（真实时间）。没等到打印一行。返回等到了没有。
func _until(cond: Callable, limit: float) -> bool:
	var start: int = Time.get_ticks_msec()
	while not cond.call() and (Time.get_ticks_msec() - start) / 1000.0 < limit:
		await get_tree().process_frame
	if not cond.call():
		print("  （等了 %.0f 秒没等到）" % limit)
		return false
	return true
