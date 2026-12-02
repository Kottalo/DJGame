class_name Fx
extends RefCounted
## 画面上反复用到的几个小动作（弹一下、左右抖、画面震、飘字、新画面淡入）。都是静态函数；Tween 挂在被动的那个控件上。
## （从 CapitalHero 抄来的同一套，数字一样。）

## 左右抖的幅度（像素，一下接一下，最后回到原位）：按不了的大按钮 / 小一点的东西。
const SHAKE_BUTTON: Array[float] = [-8.0, 7.0, -5.0, 3.0, 0.0]
const SHAKE_SMALL: Array[float] = [-6.0, 5.0, -4.0, 2.0, 0.0]
## 画面震的路线（乘上幅度），最后回到原位。
const QUAKE: Array[Vector2] = [Vector2(-1.0, 0.6), Vector2(0.9, -0.7), Vector2(-0.6, -0.5), Vector2(0.5, 0.6), Vector2(-0.25, 0.2), Vector2.ZERO]

## 换画面以后头几帧会很长：进场的动画要是马上开始，Tween 第一步就吃到这么长的一帧，看着像闪出来的。
## settled 等画面真的画过、一帧的时间回到正常（至少 SETTLE_MIN_FRAMES 帧，最多 SETTLE_MAX_FRAMES 帧）。
const SETTLE_MIN_FRAMES := 2
const SETTLE_MAX_FRAMES := 12
const SETTLE_DELTA := 0.034


static func settled(node: Node) -> void:
	var tree: SceneTree = node.get_tree()
	for i: int in SETTLE_MAX_FRAMES:
		await tree.process_frame
		if not is_instance_valid(node) or not node.is_inside_tree():
			return
		if i + 1 >= SETTLE_MIN_FRAMES and node.get_process_delta_time() / maxf(Engine.time_scale, 0.001) <= SETTLE_DELTA:
			return


## 新画面从黑里淡出来（fade 是盖在最上面的那块）：先盖着等头几帧过去，再用 time 秒淡掉。_ready 里调，不用 await。
static func fade_in(fade: ColorRect, time: float = 0.3) -> void:
	fade.color.a = 1.0
	await settled(fade)
	if is_instance_valid(fade) and fade.is_inside_tree():
		fade.create_tween().tween_property(fade, "color:a", 0.0, time)


## 弹一下：以中心为准放大到 peak 倍，再弹回原大小（back 秒）。
static func pop(c: Control, peak: float = 1.3, back: float = 0.2) -> Tween:
	if c.has_meta(&"fx_pop"):
		var old: Tween = c.get_meta(&"fx_pop") as Tween
		if old and old.is_valid():
			old.kill()
	c.pivot_offset = c.size / 2.0
	var t: Tween = c.create_tween()
	t.tween_property(c, "scale", Vector2.ONE * peak, 0.08)
	t.tween_property(c, "scale", Vector2.ONE, back).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	c.set_meta(&"fx_pop", t)
	return t


## 左右抖一下，回到抖之前的位置。上一次还没抖完又抖：先摆回原位再抖（不会越抖越偏）。
static func shake(c: Control, steps: Array[float] = SHAKE_BUTTON, step_time: float = 0.04) -> Tween:
	if c.has_meta(&"fx_shake"):
		var old: Tween = c.get_meta(&"fx_shake") as Tween
		if old and old.is_valid():
			old.kill()
			c.position.x = float(c.get_meta(&"fx_shake_home"))
	var home: float = c.position.x
	var t: Tween = c.create_tween()
	for dx: float in steps:
		t.tween_property(c, "position:x", home + dx, step_time)
	c.set_meta(&"fx_shake", t)
	c.set_meta(&"fx_shake_home", home)
	return t


## 画面震一下（一段拿了很多分的时候）：上下左右晃几下，幅度越来越小，回到原位。amp：最大偏多少像素。
static func quake(c: Control, amp: float = 10.0, step_time: float = 0.035) -> Tween:
	if c.has_meta(&"fx_quake"):
		var old: Tween = c.get_meta(&"fx_quake") as Tween
		if old and old.is_valid():
			old.kill()
			c.position = c.get_meta(&"fx_quake_home") as Vector2
	var home: Vector2 = c.position
	var t: Tween = c.create_tween()
	for d: Vector2 in QUAKE:
		t.tween_property(c, "position", home + d * amp, step_time)
	c.set_meta(&"fx_quake", t)
	c.set_meta(&"fx_quake_home", home)
	return t


## 一块牌子带着一句话冒出来、往上飘 rise 像素、淡出（“+3”“升调 ×2”）。
## plate 是大小跟着字的牌子（FitPlate），label 是它里面那行字。at 是牌子上边的中点（plate 父节点的坐标）；
## above = true 时 at 是它要悬在上面的那个点：牌子的底边离它 8 像素。
## old：上一次的 Tween（还没飘完的先停掉）。返回这一次的。
static func float_up(plate: FitPlate, label: Label, text: String, at: Vector2, rise: float, old: Tween = null, above: bool = false) -> Tween:
	label.text = text
	if old:
		old.kill()
	plate.fit()
	var top: float = at.y - plate.size.y - 8.0 if above else at.y
	plate.position = Vector2(at.x - plate.size.x * 0.5, top)
	plate.modulate.a = 1.0
	plate.pivot_offset = plate.size / 2.0
	plate.scale = Vector2.ONE * 0.6
	var t: Tween = plate.create_tween()
	t.tween_property(plate, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(plate, "position:y", top - rise, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(plate, "modulate:a", 0.0, 0.5).set_delay(0.45)
	return t
