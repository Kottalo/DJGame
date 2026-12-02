class_name StudioGrid
extends Control
## Tracklist 的格子（编排区中间那块）：画轨道、拍子线、小节线和段落线；轨道上的 Clip（ClipBlock）摆在 %Blocks 里。
## 拖进来的东西在这里接：Clip 的左边吸到最近的小节线上（拖到最后几小节会往回靠），放得下画绿框、放不下画红框。
## 放、挪、拿掉都只发信号，真的改编排在画面（studio.gd）里做；编排变了（Arrangement.changed）这里跟着摆。
##
## 拖的东西（drag data）是一个 Dictionary（唱片箱的卡片 ClipCard、轨道上的 ClipBlock 造的）：
##   kind：&"card"（唱片箱的卡片）或 &"block"（轨道上的 Clip）；clip：ClipData；card：唱片箱的第几张；
##   placement：挪的是哪一个（只有 block 有）；grab：鼠标离 Clip 左上角多远；preview：跟着鼠标的那张（DragPreview）。
## 落点按自己记的鼠标位置算（_input 里记的），不靠 Godot 给的 at：无窗口自测用 push_input 发的鼠标，
## Godot 的“鼠标在哪”不跟着变，自己记的会。

signal card_dropped(card: int, track: int, start: int)
signal block_moved(p: Placement, track: int, start: int)
signal drop_denied
signal remove_requested(p: Placement)

## 一小节多宽、一轨多高（段落、小节尺、每小节的结算格、左边的轨道头都按这个对齐）。
const BAR_W := 104.0
const TRACK_H := 70.0
## Clip 和格子线之间留的空。
const PAD := Vector2(2, 3)
const BEATS := 4

@export var block_scene: PackedScene
@export_group("颜色")
@export var lane_color := Color(0.086, 0.094, 0.118)
@export var lane_alt_color := Color(0.1, 0.108, 0.137)
@export var beat_color := Color(1, 1, 1, 0.035)
@export var bar_color := Color(1, 1, 1, 0.09)
@export var section_color := Color(0.224, 0.835, 1, 0.32)
@export var now_color := Color(0.224, 0.835, 1, 0.07)

@onready var _blocks: Control = %Blocks
@onready var _ghost: Control = %Ghost
@onready var _ghost_block: ClipBlock = %GhostBlock
@onready var _ghost_frame: Panel = %GhostFrame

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
## 正在放的小节（底下铺一层淡淡的颜色；-1 不铺）。
var now_bar: int = -1:
	set(value):
		if value != now_bar:
			now_bar = value
			queue_redraw()

var _views: Dictionary = {}   # Placement → ClipBlock
var _spot: Dictionary = {}
var _mouse := Vector2(-1, -1)
var _ghost_tween: Tween


func setup(p_arrangement: Arrangement) -> void:
	arrangement = p_arrangement
	level = arrangement.level
	custom_minimum_size = Vector2(level.bars * BAR_W, level.tracks * TRACK_H)
	arrangement.changed.connect(sync)
	sync()
	queue_redraw()


## 第 track 轨、从第 start 小节起、bars 小节长的 Clip 摆在哪（格子里的坐标）。
static func slot_rect(track: int, start: int, bars: int) -> Rect2:
	return Rect2(start * BAR_W + PAD.x, track * TRACK_H + PAD.y, bars * BAR_W - PAD.x * 2.0, TRACK_H - PAD.y * 2.0)


## 按编排摆 Clip：新放的弹出来，挪了的滑过去，拿掉的缩小淡掉。
func sync() -> void:
	for p: Placement in _views.keys():
		if not arrangement.placements.has(p):
			var gone: ClipBlock = _views[p]
			_views.erase(p)
			_vanish(gone)
	for p: Placement in arrangement.placements:
		var rect: Rect2 = slot_rect(p.track, p.start, p.clip.bars)
		var view: ClipBlock = _views.get(p)
		if view == null:
			view = block_scene.instantiate()
			view.placement = p
			_blocks.add_child(view)
			view.position = rect.position
			view.size = rect.size
			view.show_clip(p.clip, p.start, level.bpm)
			view.remove_requested.connect(func(b: ClipBlock) -> void: remove_requested.emit(b.placement))
			_views[p] = view
			_appear(view)
		elif view.position != rect.position or view.start != p.start:
			view.show_clip(p.clip, p.start, level.bpm)
			view.size = rect.size
			var t: Tween = view.create_tween()
			t.tween_property(view, "position", rect.position, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		view.locked = locked


func view_of(p: Placement) -> ClipBlock:
	return _views.get(p)


## 第 bar 小节在响的 Clip 跟着拍子亮一下。
func pulse(bar: int, strength: float) -> void:
	for p: Placement in arrangement.playing_at(bar):
		var view: ClipBlock = _views.get(p)
		if view:
			view.flash(strength)


## 落点框现在在不在（自测用）。
func ghost_shown() -> bool:
	return _ghost.visible


func ghost_ok() -> bool:
	return bool(_spot.get("ok", false))


# ---------- 拖进来 ----------

func _can_drop_data(_at: Vector2, data: Variant) -> bool:
	if locked or not data is Dictionary or not (data as Dictionary).has("clip"):
		return false
	_spot = _find_spot(data)
	_show_ghost(data)
	return true


func _drop_data(_at: Vector2, data: Variant) -> void:
	var spot: Dictionary = _find_spot(data)
	_hide_ghost(data)
	if not spot["ok"]:
		drop_denied.emit()
		return
	if data["kind"] == &"card":
		card_dropped.emit(int(data["card"]), int(spot["track"]), int(spot["start"]))
	else:
		block_moved.emit(data["placement"], int(spot["track"]), int(spot["start"]))


## 落在哪：鼠标所在的那一轨；Clip 的左边（鼠标 − grab）吸到最近的小节线。ok：放不放得下。
func _find_spot(data: Dictionary) -> Dictionary:
	var at: Vector2 = get_global_transform_with_canvas().affine_inverse() * _mouse
	var clip: ClipData = data["clip"]
	var grab: Vector2 = data["grab"]
	var track: int = clampi(floori(at.y / TRACK_H), 0, level.tracks - 1)
	var start: int = arrangement.clamp_start(clip, roundi((at.x - grab.x - PAD.x) / BAR_W))
	var ok: bool = arrangement.can_place(clip, track, start, data.get("placement"))
	if ok and data["kind"] == &"card" and card_free.is_valid():
		ok = card_free.call(int(data["card"]))
	return {"track": track, "start": start, "ok": ok}


func _show_ghost(data: Dictionary) -> void:
	var clip: ClipData = data["clip"]
	var rect: Rect2 = slot_rect(_spot["track"], _spot["start"], clip.bars)
	var moved: bool = not _ghost.visible or _ghost.position != rect.position
	_ghost.position = rect.position
	_ghost.size = rect.size
	_ghost_block.size = rect.size
	_ghost_block.position = Vector2.ZERO
	_ghost_frame.theme_type_variation = &"GhostOk" if _spot["ok"] else &"GhostBad"
	if moved:
		_ghost_block.show_clip(clip, _spot["start"], level.bpm)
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
	if now_bar >= 0:
		draw_rect(Rect2(now_bar * BAR_W, 0.0, BAR_W, size.y), now_color)
	for i: int in level.bars * BEATS:
		if i % BEATS != 0:
			var x: float = i * BAR_W / BEATS
			draw_line(Vector2(x, 0.0), Vector2(x, size.y), beat_color)
	for b: int in level.bars + 1:
		var x: float = b * BAR_W
		var section_line: bool = b == 0 or b == level.bars or _section_starts_at(b)
		draw_line(Vector2(x, 0.0), Vector2(x, size.y), section_color if section_line else bar_color, 2.0 if section_line else 1.0)


func _section_starts_at(bar: int) -> bool:
	for s: SectionData in level.sections:
		if s.start == bar:
			return true
	return false
