class_name StudioGrid
extends Control
## Tracklist 的格子（编排区中间那块）：几轨 × 几段，一段 4 小节，一格放一个 Clip（Clip 一律 4 小节，ClipData.BARS）。
## 霓虹的样子：一格一张卡片（CELL 大小），格子之间留 GAP；空格子是虚线框（ui/neon/neon_slot.tscn，摆在 %Slots 里），
## 轨道上的 Clip（ClipBlock）摆在 %Blocks 里，正在放的那一段底下铺一层光（主题的 NowColumn）。
## 拖进来的东西在这里接，落点就是鼠标下面那一格（吸附；鼠标在两格之间的缝里算离得近的那一格）：
## - Clip 栏的卡片：空格子 → 绿框，放上；有 Clip 的格子 → 红框，放不下。
## - 轨道上的 Clip：空格子 → 绿框，挪过去；有 Clip 的格子 → 金框，两个互换。
## 拖着走的那张（DragPreview）一直跟着鼠标（带惯性），落点只亮一个框（%Ghost）。
## 放下去：新摆上的 / 挪过去的 Clip 从拖着的那张所在的地方（连着它歪的角度）飞进格子，落地压扁一下再弹回来。
## 放、挪、拿掉都只发信号，真的改编排在画面（studio.gd）里做；编排变了（Arrangement.changed）这里跟着摆。
## 演奏时一段开始，两段之间的缝亮一下（flash_boundary：接得好绿、接得不好红）。
##
## 拖的东西（drag data）是一个 Dictionary（Clip 栏的卡片 ClipCard、轨道上的 ClipBlock 造的）：
##   kind：&"card"（Clip 栏的卡片）或 &"block"（轨道上的 Clip）；clip：ClipData；card：Clip 栏的第几张；
##   placement：挪的是哪一个（只有 block 有）；grab：鼠标离 Clip 左上角多远；preview：跟着鼠标的那张（DragPreview）。
## 落点按自己记的鼠标位置算（_input 里记的），不靠 Godot 给的 at：无窗口自测用 push_input 发的鼠标，
## Godot 的“鼠标在哪”不跟着变，自己记的会。

signal card_dropped(card: int, track: int, slot: int)
signal block_moved(p: Placement, track: int, slot: int)
## 放不下（reason：&"taken" 那一格有 Clip 了、&"used" 这张卡放过了）。
signal drop_denied(reason: StringName)
signal remove_requested(p: Placement)

## 一格（一张卡片）多大、格子之间留多少（段落、每段的得分、左边的轨道头都按这个对齐）。
const SLOT_W := 402.0
const TRACK_H := 106.0
const GAP := Vector2(16, 14)
const CELL := Vector2(SLOT_W, TRACK_H)
## 一格加上后面的缝。
const PITCH := Vector2(SLOT_W + GAP.x, TRACK_H + GAP.y)
## 一小节在卡片上占多宽（飘字、播放头按它算）。
const BAR_W := SLOT_W / ClipData.BARS
## 正在放的那一段底下那层光比格子大多少。
const NOW_GROW := 8.0
## 放下去飞进格子要多久、落地压扁多少。
const LAND_TIME := 0.2
const LAND_SQUASH := Vector2(1.06, 0.9)

@export var block_scene: PackedScene
@export var slot_scene: PackedScene

@onready var _slots: Control = %Slots
@onready var _blocks: Control = %Blocks
@onready var _ghost: Control = %Ghost
@onready var _ghost_frame: Panel = %GhostFrame
@onready var _boundary: Panel = %Boundary

var arrangement: Arrangement
var level: LevelData
## Clip 栏的第 card 张还能不能放（一场只能放一次时，放过的不行）：画面给，func(card: int) -> bool。
var card_free: Callable
## 演奏中：不能拖、不能拿掉、不接拖进来的东西。
var locked: bool = false:
	set(value):
		locked = value
		for v: ClipBlock in _views.values():
			v.locked = value
## 正在放的那一段（底下铺一层光；-1 不铺）。
var now_slot: int = -1:
	set(value):
		if value != now_slot:
			now_slot = value
			queue_redraw()

var _views: Dictionary = {}   # Placement → ClipBlock
var _slot_views: Array = []   # [track][slot] → NeonSlot
## 编排时预览：套红框的 Clip（新摆上来的也照这个套）。
var _warned: Array = []
var _spot: Dictionary = {}
var _mouse := Vector2(-1, -1)
var _boundary_tween: Tween
## 刚放下的那张从哪里飞进来（拖着的那张的中心、角度，格子里的坐标）：sync 用掉就清空。
var _landing: Dictionary = {}


func setup(p_arrangement: Arrangement) -> void:
	arrangement = p_arrangement
	level = arrangement.level
	custom_minimum_size = grid_size(level.slots(), level.tracks)
	for t: int in level.tracks:
		var row: Array = []
		for s: int in level.slots():
			var slot: Control = slot_scene.instantiate()
			_slots.add_child(slot)
			var rect: Rect2 = slot_rect(t, s)
			slot.position = rect.position
			slot.size = rect.size
			row.append(slot)
		_slot_views.append(row)
	arrangement.changed.connect(sync)
	sync()
	queue_redraw()


## 第 track 轨、第 slot 段那一格（格子里的坐标）。
static func slot_rect(track: int, slot: int) -> Rect2:
	return Rect2(Vector2(slot * PITCH.x, track * PITCH.y), CELL)


## 几段 × 几轨的格子多大（最后一格后面不留缝）。
static func grid_size(slots: int, tracks: int) -> Vector2:
	return Vector2(slots * PITCH.x - GAP.x, tracks * PITCH.y - GAP.y)


## 演奏到第 bar_pos 小节（可以带小数）时，播放头在格子里的 x：在那一段的卡片上从左走到右，段和段之间跳过缝。
static func bar_x(bar_pos: float, slots: int) -> float:
	var slot: int = clampi(floori(bar_pos / ClipData.BARS), 0, slots - 1)
	var f: float = clampf(bar_pos / ClipData.BARS - slot, 0.0, 1.0)
	return slot * PITCH.x + f * SLOT_W


## 第 slot 段前面那条缝的正中（格子里的 x）。
static func seam_x(slot: int) -> float:
	return slot * PITCH.x - GAP.x * 0.5


## 格子里的一点在哪一格：[track, slot]，不在格子里返回 []。落在缝里的算离得近的那一格。
func cell_at(local: Vector2) -> Array:
	if level == null:
		return []
	var area := Rect2(-GAP * 0.5, size + GAP)
	if not area.has_point(local):
		return []
	var track: int = clampi(floori((local.y + GAP.y * 0.5) / PITCH.y), 0, level.tracks - 1)
	var slot: int = clampi(floori((local.x + GAP.x * 0.5) / PITCH.x), 0, level.slots() - 1)
	return [track, slot]


## 按编排摆 Clip：新放的弹出来（刚拖下去的从手上飞进来），挪了的滑过去，拿掉的缩小淡掉；空格子的虚线框跟着显示。
func sync() -> void:
	for p: Placement in _views.keys():
		if not arrangement.placements.has(p):
			var gone: ClipBlock = _views[p]
			_views.erase(p)
			_vanish(gone)
	for p: Placement in arrangement.placements:
		var rect: Rect2 = slot_rect(p.track, p.slot)
		var view: ClipBlock = _views.get(p)
		if view == null:
			view = block_scene.instantiate()
			view.placement = p
			_blocks.add_child(view)
			view.position = rect.position
			view.size = rect.size
			view.show_clip(p.clip)
			view.remove_requested.connect(_on_block_remove)
			view.set_warn(_warned.has(p))
			_views[p] = view
			if _landing.get("card") == p.card and _landing.get("kind") == &"card":
				_land(view, rect)
			else:
				_appear(view)
		elif not view.position.is_equal_approx(rect.position):
			if _landing.get("placement") == p:
				_land(view, rect)
			else:
				var t: Tween = view.create_tween()
				t.tween_property(view, "position", rect.position, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		view.locked = locked
	_landing = {}
	for t: int in _slot_views.size():
		for s: int in (_slot_views[t] as Array).size():
			((_slot_views[t] as Array)[s] as Control).visible = arrangement.at(t, s) == null
	queue_redraw()


func _on_block_remove(b: ClipBlock) -> void:
	remove_requested.emit(b.placement)


func view_of(p: Placement) -> ClipBlock:
	return _views.get(p)


func views() -> Array:
	return _views.values()


## 第 track 轨第 slot 段的空格子虚线框（自测用）。
func slot_view(track: int, slot: int) -> Control:
	return (_slot_views[track] as Array)[slot]


## 第 bar 小节在响的 Clip 跟着拍子亮一下、鼓一下。
func pulse(bar: int, strength: float) -> void:
	for p: Placement in arrangement.playing_at(bar):
		var view: ClipBlock = _views.get(p)
		if view:
			view.flash(strength * 0.7)


## 编排时预览：这些 Clip 套红框（会扣分），别的拿掉红框。
func set_warned(list: Array) -> void:
	_warned = list.duplicate()
	for p: Placement in _views:
		(_views[p] as ClipBlock).set_warn(list.has(p))


## 第 slot 段开始的那条缝（slot − 1 和 slot 之间）亮一下：good 绿、不 good 红。
func flash_boundary(slot: int, good: bool) -> void:
	_boundary.size = Vector2(_boundary.size.x, size.y)
	_boundary.position = Vector2(seam_x(slot) - _boundary.size.x * 0.5, 0.0)
	_boundary.theme_type_variation = &"BoundaryGood" if good else &"BoundaryBad"
	_boundary.visible = true
	_boundary.modulate.a = 1.0
	_boundary.pivot_offset = _boundary.size * 0.5
	if _boundary_tween:
		_boundary_tween.kill()
	_boundary_tween = create_tween()
	_boundary_tween.tween_property(_boundary, "scale", Vector2.ONE, 0.25).from(Vector2(2.2, 1.0)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_boundary_tween.tween_interval(0.25)
	_boundary_tween.tween_property(_boundary, "modulate:a", 0.0, 0.5)
	_boundary_tween.tween_callback(_boundary.hide)


## 那条缝现在亮着吗、是哪种（自测用）。
func boundary_shown() -> StringName:
	return _boundary.theme_type_variation if _boundary.visible else &""


## 第 slot 段开始的那条缝在哪（画面坐标，缝的中点）。
func boundary_global(slot: int) -> Vector2:
	return get_global_transform_with_canvas() * Vector2(seam_x(slot), size.y * 0.5)


## 落点框现在在不在（自测用）。
func ghost_shown() -> bool:
	return _ghost.visible


## 落点框是哪种：&"GhostOk" 放得下、&"GhostSwap" 互换、&"GhostBad" 放不下。
func ghost_kind() -> StringName:
	return _ghost_frame.theme_type_variation


func ghost_ok() -> bool:
	return bool(_spot.get("ok", false))


# ---------- 拖进来 ----------

func _can_drop_data(_at: Vector2, data: Variant) -> bool:
	if locked or not data is Dictionary or not (data as Dictionary).has("clip"):
		return false
	_spot = _find_spot(data)
	if _spot.is_empty():
		_ghost.visible = false
		return false
	_show_ghost()
	return true


func _drop_data(_at: Vector2, data: Variant) -> void:
	var spot: Dictionary = _find_spot(data)
	_ghost.visible = false
	if spot.is_empty():
		return
	if not spot["ok"]:
		drop_denied.emit(spot["why"])
		return
	_remember_landing(data)
	if data["kind"] == &"card":
		card_dropped.emit(int(data["card"]), int(spot["track"]), int(spot["slot"]))
	else:
		block_moved.emit(data["placement"], int(spot["track"]), int(spot["slot"]))
	_landing = {}


## 拖着的那张现在在哪、歪多少（放下去时从这里飞进格子）。
func _remember_landing(data: Dictionary) -> void:
	var preview: Variant = data.get("preview")
	if not is_instance_valid(preview):
		return
	var from: Dictionary = (preview as DragPreview).card_pose()
	var inverse: Transform2D = get_global_transform_with_canvas().affine_inverse()
	_landing = {
		"kind": data["kind"], "card": int(data.get("card", -1)), "placement": data.get("placement"),
		"center": inverse * (from["center"] as Vector2), "rotation": from["rotation"], "scale": from["scale"],
	}


## 落在哪：鼠标下面那一格。ok：放不放得下；swap：会和那一格的 Clip 互换；why：放不下的原因。
func _find_spot(data: Dictionary) -> Dictionary:
	var at: Vector2 = get_global_transform_with_canvas().affine_inverse() * _mouse
	var cell: Array = cell_at(at)
	if cell.is_empty():
		return {}
	var track: int = cell[0]
	var slot: int = cell[1]
	var there: Placement = arrangement.at(track, slot)
	var moving: Placement = data.get("placement")
	var out: Dictionary = {"track": track, "slot": slot, "ok": true, "swap": false, "why": &""}
	if data["kind"] == &"card":
		if card_free.is_valid() and not card_free.call(int(data["card"])):
			out["ok"] = false
			out["why"] = &"used"
		elif there != null:
			out["ok"] = false
			out["why"] = &"taken"
	else:
		out["swap"] = there != null and there != moving
	return out


func _show_ghost() -> void:
	var rect: Rect2 = slot_rect(_spot["track"], _spot["slot"])
	var moved: bool = not _ghost.visible or not _ghost.position.is_equal_approx(rect.position)
	_ghost.position = rect.position
	_ghost.size = rect.size
	var kind: StringName = &"GhostOk"
	if not _spot["ok"]:
		kind = &"GhostBad"
	elif _spot["swap"]:
		kind = &"GhostSwap"
	_ghost_frame.theme_type_variation = kind
	_ghost.visible = true
	if moved:
		# 换了一格：框从大一点收进来
		_ghost.pivot_offset = rect.size * 0.5
		var t: Tween = _ghost.create_tween()
		t.tween_property(_ghost, "scale", Vector2.ONE, 0.14).from(Vector2.ONE * 1.06).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _input(event: InputEvent) -> void:
	var mouse: InputEventMouse = event as InputEventMouse
	if mouse == null:
		return
	_mouse = mouse.position
	# 拖着离开了格子：收起落点框
	if _ghost.visible and event is InputEventMouseMotion and not get_global_rect().grow(GAP.x).has_point(_mouse):
		_ghost.visible = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END and is_node_ready():
		_ghost.visible = false
		_spot = {}


# ---------- 动画 ----------

## 新放上的（不是拖下来的，比如示例编排）：弹出来。
func _appear(view: ClipBlock) -> void:
	view.pivot_offset = view.size / 2.0
	view.scale = Vector2.ONE * 0.85
	view.modulate.a = 0.0
	var t: Tween = view.create_tween().set_parallel()
	t.tween_property(view, "scale", Vector2.ONE, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(view, "modulate:a", 1.0, 0.1)
	view.flash(0.9)


## 拖下来的：从手上那张的位置、角度飞进格子，落地压扁一下再弹回来，光亮一下。
func _land(view: ClipBlock, rect: Rect2) -> void:
	var half: Vector2 = rect.size * 0.5
	view.pivot_offset = half
	view.position = (_landing["center"] as Vector2) - half
	view.rotation = _landing["rotation"]
	view.scale = Vector2.ONE * float(_landing["scale"])
	view.modulate.a = 1.0
	var t: Tween = view.create_tween()
	t.set_parallel()
	t.tween_property(view, "position", rect.position, LAND_TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(view, "rotation", 0.0, LAND_TIME).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(view, "scale", LAND_SQUASH, LAND_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.chain().tween_property(view, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	t.parallel().tween_callback(view.flash.bind(1.0))


func _vanish(view: ClipBlock) -> void:
	view.placement = null
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.tooltip_text = ""
	view.pivot_offset = view.size / 2.0
	var t: Tween = view.create_tween().set_parallel()
	t.tween_property(view, "scale", Vector2.ONE * 0.8, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	t.tween_property(view, "modulate:a", 0.0, 0.16)
	t.chain().tween_callback(view.queue_free)


# ---------- 画格子 ----------

## 正在放的那一段底下铺一层光（空格子的虚线框、卡片都是节点，不在这里画）。
func _draw() -> void:
	if level == null or now_slot < 0:
		return
	var rect := Rect2(Vector2(now_slot * PITCH.x, 0.0), Vector2(SLOT_W, size.y)).grow(NOW_GROW)
	draw_style_box(get_theme_stylebox(&"panel", &"NowColumn"), rect)
