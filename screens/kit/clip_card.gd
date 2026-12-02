class_name ClipCard
extends NeonTile
## Clip 栏里的一张 Clip。样子是霓虹的 Clip 卡片（场景继承 ui/neon/neon_tile.tscn），节点在 clip_card.tscn：
## 多了“已放上”的那一层（%Mask）和右上角的“试听中”（%Listen）。特效写在 tooltip 里（贴在卡片上面，ClipBlock.make_tip）。
## Clip 一律 4 小节（占 Tracklist 一格），所以不写长度。
## - 拖到轨道上就是放（落点由格子 StudioGrid 接，拖的东西的格式见 grid.gd）；拖着走的那张带惯性（DragPreview）。
## - 点一下试听，再点一下停。
## - 一场只能放一次（Game.one_use）时，放上去以后盖上“已放上”，拖不动（拖了抖一下，发 drag_refused）。

## 点了一下（没拖）：画面放 / 停试听。
signal listen_requested(card: ClipCard)
## 想拖一张已经放上去的（一场只能放一次时）。
signal drag_refused(card: ClipCard)

const DRAG_PREVIEW := "res://screens/kit/drag_preview.tscn"
const MASK_FADE := 0.15

## Clip 栏里的第几张。
var index: int = -1
## 已经放上轨道了（一场只能放一次时才会是 true）。
var used: bool = false
## 演奏中：不能拖、不能试听。
var locked: bool = false

var _press := Vector2(-1, -1)
var _mask_tween: Tween
var _listen_tween: Tween


func show_card(c: ClipData, i: int) -> void:
	index = i
	show_clip(c)
	tooltip_text = c.title


## 盖上 / 拿掉“已放上”。
func set_used(value: bool, animate: bool = true) -> void:
	if value == used:
		return
	used = value
	var mask: Control = %Mask
	if _mask_tween:
		_mask_tween.kill()
	if not animate:
		mask.visible = value
		mask.modulate.a = 1.0
		return
	mask.visible = true
	_mask_tween = create_tween()
	_mask_tween.tween_property(mask, "modulate:a", 1.0 if value else 0.0, MASK_FADE).from(0.0 if value else 1.0)
	if not value:
		_mask_tween.tween_callback(mask.hide)


## 试听中：右上角挂着“试听中”，跟着呼吸一样一亮一暗；卡片的光一直亮着。
func set_listening(on: bool) -> void:
	var tag: Control = %Listen
	tag.visible = on
	if _listen_tween:
		_listen_tween.kill()
		_listen_tween = null
	if on:
		flash(0.8)
		_listen_tween = create_tween().set_loops()
		_listen_tween.tween_property(tag, "modulate:a", 0.55, 0.45).set_trans(Tween.TRANS_SINE)
		_listen_tween.tween_property(tag, "modulate:a", 1.0, 0.45).set_trans(Tween.TRANS_SINE)
	else:
		tag.modulate.a = 1.0


func listening() -> bool:
	return (%Listen as Control).visible


func _get_drag_data(_at: Vector2) -> Variant:
	if clip == null or locked or index < 0:
		return null
	if used:
		Fx.shake(self, Fx.SHAKE_SMALL)
		drag_refused.emit(self)
		return null
	var preview: DragPreview = (load(DRAG_PREVIEW) as PackedScene).instantiate()
	# 拿卡片时手捏在卡片的正中（拖着走的那张是 Tracklist 一格那么大）
	var grab: Vector2 = StudioGrid.CELL * 0.5
	preview.setup(clip, grab)
	set_drag_preview(preview)
	Game.sfx("place", -9.0, 1.35)
	return {"kind": &"card", "clip": clip, "card": index, "grab": grab, "preview": preview}


func _gui_input(event: InputEvent) -> void:
	var mb: InputEventMouseButton = event as InputEventMouseButton
	if mb == null or mb.button_index != MOUSE_BUTTON_LEFT:
		return
	if mb.pressed:
		_press = mb.position
	elif _press.x >= 0.0:
		# 拖起来的话松开不会到这里（Godot 拖的时候把鼠标交给落点）；挪了一点点也算点
		if mb.position.distance_to(_press) < 8.0 and not locked:
			listen_requested.emit(self)
		_press = Vector2(-1, -1)


func _make_custom_tooltip(_for_text: String) -> Object:
	if clip == null:
		return null
	return ClipBlock.make_tip(clip, paint.glow if paint else Color.WHITE)


## tooltip 贴在卡片上面（Clip 栏在画面最下面）。
func _tooltip_anchor() -> Rect2:
	return get_global_rect()


func _tooltip_side() -> int:
	return TipLayer.Side.TOP
