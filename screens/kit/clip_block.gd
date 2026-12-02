class_name ClipBlock
extends NeonTile
## Tracklist 上的一个 Clip（占一格：一轨里的一段）。样子是霓虹的 Clip 卡片（场景继承 ui/neon/neon_tile.tscn），
## 节点在 clip_block.tscn（多一个红框 %Warn）。
## - 拖着挪（落点由格子 StudioGrid 接：拖到空格子就挪过去，拖到有 Clip 的格子就互换）、右键拿掉；
##   鼠标停住时 tooltip 贴在卡片旁边（clip_tip）：名字、音部 · 风格 · 节奏型、特效、每小节几分。
## - 演奏时跟着拍子闪（flash）；算到加分的规则亮绿光（cheer），算到扣分的规则红框亮、抖一下（hurt）。
## - 编排时预览：会扣分的 Clip 套着红框（set_warn）。
## - 也用在拖着走的那张（DragPreview）里：那里没有 placement，不接鼠标。
## 根节点 mouse_filter 是 Pass：拖着东西停在 Clip 上时，Godot 往上找到格子去接（格子在 grid.gd）。

signal remove_requested(block: ClipBlock)

const DRAG_PREVIEW := "res://screens/kit/drag_preview.tscn"
const TIP := preload("res://ui/neon/neon_technic_tip.tscn")
## 拖着挪的时候，原来那张淡成多少。
const DRAGGED_ALPHA := 0.25
const GOOD_GLOW := Color(0.45, 1.0, 0.65)

## Tracklist 上的哪一个（拖着走的那张没有）。
var placement: Placement
var locked: bool = false
var _warn_tween: Tween


func show_clip(c: ClipData, look: NeonLook = null) -> void:
	super.show_clip(c, look)
	tooltip_text = c.title if placement else ""


## tooltip 上名字旁边的小标签：音部、风格，鼓再加上节奏型（“DRUM · House · 四拍”）。
static func tag_text(c: ClipData) -> String:
	var part: PartData = Catalog.part(c.part)
	var words: PackedStringArray = [part.tag() if part else str(c.part).to_upper(), Catalog.genre_title(c.genre)]
	var groove: String = c.groove_title()
	if groove != "":
		words.append(groove)
	return " · ".join(words)


## 一张 Clip 的 tooltip（轨道上的、Clip 栏的都用它）。
static func make_tip(c: ClipData, tint: Color) -> Control:
	var tip: NeonTechnicTip = TIP.instantiate()
	var lines: PackedStringArray = []
	for line: String in [c.describe(), c.stack_text()]:
		if line != "":
			lines.append(line)
	tip.show_technic(c.title, "\n".join(lines) if not lines.is_empty() else "没有特效", "每小节 +%d" % c.value, tint, tag_text(c))
	return tip


## 算到加分的规则：亮一下绿光。
func cheer() -> void:
	flash(1.0, GOOD_GLOW, 0.6)


## 算到扣分的规则：红框亮一下、左右抖一下。
func hurt() -> void:
	var warn: Control = %Warn
	if _warn_tween:
		_warn_tween.kill()
	var was_on: bool = warn.visible and warn.modulate.a >= 1.0
	warn.visible = true
	warn.modulate.a = 1.0
	_warn_tween = create_tween()
	_warn_tween.tween_interval(0.9)
	if not was_on:
		_warn_tween.tween_property(warn, "modulate:a", 0.0, 0.3)
		_warn_tween.tween_callback(warn.hide)
	Fx.shake(self, Fx.SHAKE_SMALL)


## 编排时预览：会扣分的套着红框。
func set_warn(on: bool) -> void:
	if _warn_tween:
		_warn_tween.kill()
	var warn: Control = %Warn
	warn.visible = on
	warn.modulate.a = 1.0


func warned() -> bool:
	return (%Warn as Control).visible


func _get_drag_data(at: Vector2) -> Variant:
	if placement == null or locked:
		return null
	var preview: DragPreview = (load(DRAG_PREVIEW) as PackedScene).instantiate()
	preview.setup(clip, at)
	set_drag_preview(preview)
	modulate.a = DRAGGED_ALPHA
	Game.sfx("place", -9.0, 1.35)
	return {"kind": &"block", "clip": clip, "card": placement.card, "placement": placement, "grab": at, "preview": preview}


func _gui_input(event: InputEvent) -> void:
	var mb: InputEventMouseButton = event as InputEventMouseButton
	if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT and placement and not locked:
		accept_event()
		remove_requested.emit(self)


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END and placement:
		modulate.a = 1.0


func _make_custom_tooltip(_for_text: String) -> Object:
	if clip == null:
		return null
	return make_tip(clip, paint.glow if paint else Color.WHITE)


## tooltip 贴在卡片旁边（先放下面，放不下换方向：ui/tip_layer.gd）。
func _tooltip_anchor() -> Rect2:
	return get_global_rect()
