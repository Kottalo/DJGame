class_name ClipCard
extends PanelContainer
## 唱片箱里的一张 Clip：色条（音部、长度）、名字、每响一小节给的分、风格、特效。节点在 clip_card.tscn。
## - 拖到轨道上就是放（落点由格子 StudioGrid 接，拖的东西的格式见 grid.gd）；点一下试听，再点一下停。
## - 一场只能放一次（Game.one_use）时，放上去以后盖上“已放上轨道”，拖不动（拖了抖一下，发 drag_refused）。
## - 也拿来当 tooltip（轨道上的 Clip 停住时）：as_tooltip() 以后不接鼠标、不显示状态。

## 点了一下（没拖）：画面放 / 停试听。
signal listen_requested(card: ClipCard)
## 想拖一张已经放上去的（一场只能放一次时）。
signal drag_refused(card: ClipCard)

const DRAG_PREVIEW := "res://screens/kit/drag_preview.tscn"
const MASK_FADE := 0.15

var clip: ClipData
## 唱片箱里的第几张（-1：不是唱片箱里的，比如 tooltip）。
var index: int = -1
## 已经放上轨道了（一场只能放一次时才会是 true）。
var used: bool = false
## 演奏中：不能拖、不能试听。
var locked: bool = false

var _press := Vector2(-1, -1)
var _mask_tween: Tween


func show_clip(c: ClipData, i: int = -1) -> void:
	clip = c
	index = i
	var part: PartData = Catalog.part(c.part)
	var genre: GenreData = Catalog.genre(c.genre)
	(%Stripe as Control).self_modulate = part.color if part else Color.WHITE
	(%Part as Label).text = part.tag() if part else str(c.part).to_upper()
	(%Bars as Label).text = "%d 小节" % c.bars
	(%Title as Label).text = c.title
	(%Value as Label).text = "+%d" % c.value
	(%GenreText as Label).text = genre.title if genre else str(c.genre)
	var genre_color: Color = genre.color if genre else Color.WHITE
	(%Genre as Control).self_modulate = genre_color
	(%GenreText as Control).modulate = genre_color
	var effect: String = c.describe()
	(%Effect as Label).text = effect
	(%Effect as Control).visible = effect != ""
	(%NoEffect as Control).visible = effect == ""


## 盖上 / 拿掉“已放上轨道”。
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


## 试听中：色条上写着“试听中”，外框亮着。
func set_listening(on: bool) -> void:
	(%Listen as Control).visible = on
	(%Hover as Control).visible = on or _hovered()


## 当 tooltip 用：不接鼠标，不显示状态。
func as_tooltip() -> void:
	_ignore_mouse(self)
	(%Mask as Control).visible = false
	(%Hover as Control).visible = false


func _ignore_mouse(node: Node) -> void:
	if node is Control:
		(node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child: Node in node.get_children():
		_ignore_mouse(child)


func _get_drag_data(_at: Vector2) -> Variant:
	if clip == null or locked or index < 0:
		return null
	if used:
		Fx.shake(self, Fx.SHAKE_SMALL)
		drag_refused.emit(self)
		return null
	var preview: DragPreview = (load(DRAG_PREVIEW) as PackedScene).instantiate()
	# 拿卡片时鼠标在 Clip 第一小节的正中
	var grab := Vector2(StudioGrid.BAR_W * 0.5 - StudioGrid.PAD.x, StudioGrid.TRACK_H * 0.5 - StudioGrid.PAD.y)
	preview.setup(clip, 0, grab)
	set_drag_preview(preview)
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


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_ENTER or what == NOTIFICATION_MOUSE_EXIT:
		if is_node_ready() and mouse_filter != MOUSE_FILTER_IGNORE:
			(%Hover as Control).visible = what == NOTIFICATION_MOUSE_ENTER or (%Listen as Control).visible


func _hovered() -> bool:
	return get_global_rect().has_point(get_global_mouse_position())
