class_name ClipBlock
extends Control
## Tracklist 上的一个 Clip（占一格：一轨里的一段）：上面一条音部颜色的头（名字、风格和鼓的节奏型），下面是这一段声音的波形。
## 节点在 clip_block.tscn。
## - 拖着挪（落点由格子 StudioGrid 接：拖到空格子就挪过去，拖到有 Clip 的格子就互换）、右键拿掉；鼠标停住时 tooltip 是它的卡片。
## - 演奏时跟着拍子闪（flash）；算到加分的规则亮一下绿的（cheer），算到扣分的规则红框、抖一下（hurt）。
## - 编排时预览：会扣分的 Clip 套着红框（set_warn）。
## - 也用在拖着走的那张（DragPreview）和格子上的落点框（Ghost）里：那两处没有 placement，不接鼠标。
## 根节点 mouse_filter 是 Pass：拖着东西停在 Clip 上时，Godot 往上找到格子去接（格子在 grid.gd）。

signal remove_requested(block: ClipBlock)

const CARD_SCENE := "res://screens/kit/clip_card.tscn"
const DRAG_PREVIEW := "res://screens/kit/drag_preview.tscn"
## 拖着挪的时候，原来那张淡成多少。
const DRAGGED_ALPHA := 0.3
const GOOD_GLOW := Color(0.45, 1.0, 0.65)

var clip: ClipData
## Tracklist 上的哪一个（拖着走的那张、落点框里的没有）。
var placement: Placement
var start: int = 0
var bpm: int = 140
var locked: bool = false
var _glow: Tween
var _color := Color.WHITE
var _warn_tween: Tween


func show_clip(c: ClipData, p_start: int, p_bpm: int) -> void:
	clip = c
	start = p_start
	bpm = p_bpm
	var part: PartData = Catalog.part(c.part)
	_color = part.color if part else Color.WHITE
	(%Head as Control).self_modulate = _color
	(%Body as Control).self_modulate = _color
	(%Glow as Control).self_modulate = _color.lightened(0.5)
	(%Name as Label).text = c.title
	(%Tag as Label).text = tag_text(c)
	(%Wave as ClipWave).show_clip(c, p_start, p_bpm, Color(_color.lightened(0.45), 0.9))
	tooltip_text = c.title if placement else ""


## 头上右边的小字：风格，鼓再加上节奏型（“House · 四拍”）。
static func tag_text(c: ClipData) -> String:
	var genre: String = Catalog.genre_title(c.genre)
	var groove: String = c.groove_title()
	return genre if groove == "" else "%s · %s" % [genre, groove]


## 跟着拍子亮一下（strength 0–1：一小节的第一拍亮一点）。
func flash(strength: float, color: Color = Color(0, 0, 0, 0)) -> void:
	var glow: Control = %Glow
	if _glow:
		_glow.kill()
	glow.self_modulate = _color.lightened(0.5) if color.a == 0.0 else color
	glow.modulate.a = maxf(glow.modulate.a, strength)
	_glow = create_tween()
	_glow.tween_property(glow, "modulate:a", 0.0, 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## 算到加分的规则：亮一下绿的。
func cheer() -> void:
	flash(1.0, GOOD_GLOW)
	if _glow:
		_glow.set_speed_scale(0.5)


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
	preview.setup(clip, start, at)
	set_drag_preview(preview)
	modulate.a = DRAGGED_ALPHA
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
	var card: ClipCard = (load(CARD_SCENE) as PackedScene).instantiate()
	card.show_clip(clip)
	card.as_tooltip()
	return card
