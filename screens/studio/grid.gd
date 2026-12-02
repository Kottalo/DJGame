class_name StudioGrid
extends Control
## Tracklist 的格子（编排区中间那块）：几轨 × 几段，一段 4 小节，一格放一个 Clip（Clip 一律 4 小节，ClipData.BARS）。
## 画轨道、空格子的虚框（主题里的 GridCell）、拍子线、小节线和段落线；轨道上的 Clip（ClipBlock）摆在 %Blocks 里。
## 拖进来的东西在这里接，落点就是鼠标下面那一格（吸附）：
## - 唱片箱的卡片：空格子 → 绿框，放上；有 Clip 的格子 → 红框，放不下。
## - 轨道上的 Clip：空格子 → 绿框，挪过去；有 Clip 的格子 → 金框，两个互换。
## 放、挪、拿掉都只发信号，真的改编排在画面（studio.gd）里做；编排变了（Arrangement.changed）这里跟着摆。
## 演奏时一段开始，两段之间那条线亮一下（flash_boundary：接得好绿、接得不好红）。
##
## 拖的东西（drag data）是一个 Dictionary（唱片箱的卡片 ClipCard、轨道上的 ClipBlock 造的）：
##   kind：&"card"（唱片箱的卡片）或 &"block"（轨道上的 Clip）；clip：ClipData；card：唱片箱的第几张；
##   placement：挪的是哪一个（只有 block 有）；grab：鼠标离 Clip 左上角多远；preview：跟着鼠标的那张（DragPreview）。
## 落点按自己记的鼠标位置算（_input 里记的），不靠 Godot 给的 at：无窗口自测用 push_input 发的鼠标，
## Godot 的“鼠标在哪”不跟着变，自己记的会。

signal card_dropped(card: int, track: int, slot: int)
signal block_moved(p: Placement, track: int, slot: int)
## 放不下（reason：&"taken" 那一格有 Clip 了、&"used" 这张卡放过了）。
signal drop_denied(reason: StringName)
signal remove_requested(p: Placement)

## 一小节多宽、一轨多高（段落、小节尺、每段的结算格、左边的轨道头都按这个对齐）。
const BAR_W := 104.0
const TRACK_H := 80.0
## 一段（一格）多宽。
const SLOT_W := BAR_W * ClipData.BARS
## Clip 和格子线之间留的空。
const PAD := Vector2(2, 3)
const BEATS := 4

@export var block_scene: PackedScene
@export_group("颜色")
@export var lane_color := Color(0.086, 0.094, 0.118)
@export var lane_alt_color := Color(0.1, 0.108, 0.137)
@export var beat_color := Color(1, 1, 1, 0.03)
@export var bar_color := Color(1, 1, 1, 0.07)
@export var slot_color := Color(0.224, 0.835, 1, 0.32)
@export var now_color := Color(0.224, 0.835, 1, 0.07)

@onready var _blocks: Control = %Blocks
@onready var _ghost: Control = %Ghost
@onready var _ghost_block: ClipBlock = %GhostBlock
@onready var _ghost_frame: Panel = %GhostFrame
@onready var _boundary: Panel = %Boundary

var arrangement: Arrangement
var level: LevelData
## 唱片箱的第 card 张还能不能放（一场只能放一次时，放过的不行）：画面给，func(card: int) -> bool。
var card_free: Callable
## 演奏中：不能拖、不能拿掉、不接拖进来的东西。
var locked: bool = false:
	set(value):
		locked = value
		for v: ClipBlock in _views.values():
			v.locked = value
## 正在放的那一段（底下铺一层淡淡的颜色；-1 不铺）。
var now_slot: int = -1:
	set(value):
		if value != now_slot:
			now_slot = value
			queue_redraw()

var _views: Dictionary = {}   # Placement → ClipBlock
## 编排时预览：套红框的 Clip（新摆上来的也照这个套）。
var _warned: Array = []
var _spot: Dictionary = {}
var _mouse := Vector2(-1, -1)
var _boundary_tween: Tween


func setup(p_arrangement: Arrangement) -> void:
	arrangement = p_arrangement
	level = arrangement.level
	custom_minimum_size = Vector2(level.slots() * SLOT_W, level.tracks * TRACK_H)
	arrangement.changed.connect(sync)
	sync()
	queue_redraw()


## 第 track 轨、第 slot 段的 Clip 摆在哪（格子里的坐标）。
static func slot_rect(track: int, slot: int) -> Rect2:
	return Rect2(slot * SLOT_W + PAD.x, track * TRACK_H + PAD.y, SLOT_W - PAD.x * 2.0, TRACK_H - PAD.y * 2.0)


## 格子里的一点在哪一格：[track, slot]，不在格子里返回 []。
func cell_at(local: Vector2) -> Array:
	if level == null or local.x < 0.0 or local.y < 0.0:
		return []
	var track: int = floori(local.y / TRACK_H)
	var slot: int = floori(local.x / SLOT_W)
	if track >= level.tracks or slot >= level.slots():
		return []
	return [track, slot]


## 按编排摆 Clip：新放的弹出来，挪了的滑过去，拿掉的缩小淡掉。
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
			view.show_clip(p.clip, p.start, level.bpm)
			view.remove_requested.connect(_on_block_remove)
			view.set_warn(_warned.has(p))
			_views[p] = view
			_appear(view)
		elif not view.position.is_equal_approx(rect.position) or view.start != p.start:
			view.show_clip(p.clip, p.start, level.bpm)
			view.size = rect.size
			var t: Tween = view.create_tween()
			t.tween_property(view, "position", rect.position, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		view.locked = locked
	queue_redraw()


func _on_block_remove(b: ClipBlock) -> void:
	remove_requested.emit(b.placement)


func view_of(p: Placement) -> ClipBlock:
	return _views.get(p)


func views() -> Array:
	return _views.values()


## 第 bar 小节在响的 Clip 跟着拍子亮一下。
func pulse(bar: int, strength: float) -> void:
	for p: Placement in arrangement.playing_at(bar):
		var view: ClipBlock = _views.get(p)
		if view:
			view.flash(strength)


## 编排时预览：这些 Clip 套红框（会扣分），别的拿掉红框。
func set_warned(list: Array) -> void:
	_warned = list.duplicate()
	for p: Placement in _views:
		(_views[p] as ClipBlock).set_warn(list.has(p))


## 第 slot 段开始的那条线（slot − 1 和 slot 之间）亮一下：good 绿、不 good 红。
func flash_boundary(slot: int, good: bool) -> void:
	_boundary.position = Vector2(slot * SLOT_W - _boundary.size.x * 0.5, 0.0)
	_boundary.size.y = size.y
	_boundary.theme_type_variation = &"BoundaryGood" if good else &"BoundaryBad"
	_boundary.visible = true
	_boundary.modulate.a = 1.0
	if _boundary_tween:
		_boundary_tween.kill()
	_boundary_tween = create_tween()
	_boundary_tween.tween_interval(0.35)
	_boundary_tween.tween_property(_boundary, "modulate:a", 0.0, 0.5)
	_boundary_tween.tween_callback(_boundary.hide)


## 那条线现在亮着吗、是哪种（自测用）。
func boundary_shown() -> StringName:
	return _boundary.theme_type_variation if _boundary.visible else &""


## 第 slot 段开始的那条线在哪（画面坐标，线的中点）。
func boundary_global(slot: int) -> Vector2:
	return get_global_transform_with_canvas() * Vector2(slot * SLOT_W, size.y * 0.5)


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
		_hide_ghost(data)
		return false
	_show_ghost(data)
	return true


func _drop_data(_at: Vector2, data: Variant) -> void:
	var spot: Dictionary = _find_spot(data)
	_hide_ghost(data)
	if spot.is_empty():
		return
	if not spot["ok"]:
		drop_denied.emit(spot["why"])
		return
	if data["kind"] == &"card":
		card_dropped.emit(int(data["card"]), int(spot["track"]), int(spot["slot"]))
	else:
		block_moved.emit(data["placement"], int(spot["track"]), int(spot["slot"]))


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


func _show_ghost(data: Dictionary) -> void:
	var clip: ClipData = data["clip"]
	var rect: Rect2 = slot_rect(_spot["track"], _spot["slot"])
	var moved: bool = not _ghost.visible or not _ghost.position.is_equal_approx(rect.position)
	_ghost.position = rect.position
	_ghost.size = rect.size
	_ghost_block.size = rect.size
	_ghost_block.position = Vector2.ZERO
	var kind: StringName = &"GhostOk"
	if not _spot["ok"]:
		kind = &"GhostBad"
	elif _spot["swap"]:
		kind = &"GhostSwap"
	_ghost_frame.theme_type_variation = kind
	if moved:
		_ghost_block.show_clip(clip, int(_spot["slot"]) * ClipData.BARS, level.bpm)
	_ghost.visible = true
	var preview: Variant = data.get("preview")
	if is_instance_valid(preview):
		(preview as Control).visible = false


func _hide_ghost(data: Variant = null) -> void:
	_ghost.visible = false
	if data is Dictionary:
		var preview: Variant = (data as Dictionary).get("preview")
		if is_instance_valid(preview):
			(preview as Control).visible = true


func _input(event: InputEvent) -> void:
	var mouse: InputEventMouse = event as InputEventMouse
	if mouse == null:
		return
	_mouse = mouse.position
	# 拖着离开了格子：收起落点框，露出跟着鼠标的那张
	if _ghost.visible and event is InputEventMouseMotion and not get_global_rect().has_point(_mouse):
		_hide_ghost(get_viewport().gui_get_drag_data())


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END and is_node_ready():
		_ghost.visible = false
		_spot = {}


# ---------- 动画 ----------

func _appear(view: ClipBlock) -> void:
	view.pivot_offset = view.size / 2.0
	view.scale = Vector2.ONE * 0.9
	view.modulate.a = 0.0
	var t: Tween = view.create_tween().set_parallel()
	t.tween_property(view, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(view, "modulate:a", 1.0, 0.1)
	view.flash(0.9)


func _vanish(view: ClipBlock) -> void:
	view.placement = null
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.tooltip_text = ""
	view.pivot_offset = view.size / 2.0
	var t: Tween = view.create_tween().set_parallel()
	t.tween_property(view, "scale", Vector2.ONE * 0.85, 0.14)
	t.tween_property(view, "modulate:a", 0.0, 0.14)
	t.chain().tween_callback(view.queue_free)


# ---------- 画格子 ----------

func _draw() -> void:
	if level == null:
		return
	for t: int in level.tracks:
		draw_rect(Rect2(0.0, t * TRACK_H, size.x, TRACK_H), lane_alt_color if t % 2 == 1 else lane_color)
	if now_slot >= 0:
		draw_rect(Rect2(now_slot * SLOT_W, 0.0, SLOT_W, size.y), now_color)
	for i: int in level.bars * BEATS:
		if i % BEATS != 0:
			var x: float = i * BAR_W / BEATS
			draw_line(Vector2(x, 0.0), Vector2(x, size.y), beat_color)
	for b: int in level.bars + 1:
		var x: float = b * BAR_W
		var slot_line: bool = b % ClipData.BARS == 0
		draw_line(Vector2(x, 0.0), Vector2(x, size.y), slot_color if slot_line else bar_color, 2.0 if slot_line else 1.0)
	for t: int in range(1, level.tracks):
		draw_line(Vector2(0.0, t * TRACK_H), Vector2(size.x, t * TRACK_H), bar_color, 1.0)
	# 空格子：虚的框（样子在主题的 GridCell 里）
	var empty_box: StyleBox = get_theme_stylebox(&"panel", &"GridCell")
	for t: int in level.tracks:
		for s: int in level.slots():
			if arrangement.at(t, s) == null:
				draw_style_box(empty_box, slot_rect(t, s))
