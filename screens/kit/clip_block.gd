class_name ClipBlock
extends Control
## 轨道上的一个 Clip：上面一条音部颜色的头（名字），下面是这一段声音的波形。节点在 clip_block.tscn。
## - 拖着挪（落点由格子 StudioGrid 接）、右键拿掉；鼠标停住时 tooltip 是它的卡片（ClipCard）。
## - 演奏时跟着拍子闪（flash）。
## - 也用在拖着走的那张（DragPreview）和格子上的落点框（Ghost）里：那两处没有 placement，不接鼠标。
## 根节点 mouse_filter 是 Pass：拖着东西停在 Clip 上时，Godot 往上找到格子去接（格子在 grid.gd）。

signal remove_requested(block: ClipBlock)

const CARD_SCENE := "res://screens/kit/clip_card.tscn"
const DRAG_PREVIEW := "res://screens/kit/drag_preview.tscn"
## 拖着挪的时候，原来那张淡成多少。
const DRAGGED_ALPHA := 0.3

var clip: ClipData
## 轨道上的哪一个（拖着走的那张、落点框里的没有）。
var placement: Placement
var start: int = 0
var bpm: int = 140
var locked: bool = false
var _glow: Tween


func show_clip(c: ClipData, p_start: int, p_bpm: int) -> void:
	clip = c
	start = p_start
	bpm = p_bpm
	var part: PartData = Catalog.part(c.part)
	var color: Color = part.color if part else Color.WHITE
	(%Head as Control).self_modulate = color
	(%Body as Control).self_modulate = color
	(%Glow as Control).self_modulate = color.lightened(0.5)
	(%Name as Label).text = c.title
	(%Wave as ClipWave).show_clip(c, p_start, p_bpm, Color(color.lightened(0.45), 0.9))
	tooltip_text = c.title if placement else ""


## 跟着拍子亮一下（strength 0–1：一小节的第一拍亮一点）。
func flash(strength: float) -> void:
	var glow: Control = %Glow
	if _glow:
		_glow.kill()
	glow.modulate.a = maxf(glow.modulate.a, strength)
	_glow = create_tween()
	_glow.tween_property(glow, "modulate:a", 0.0, 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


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
