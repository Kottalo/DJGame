extends PanelContainer
## 唱片箱这一块：轨道上的 Clip 拖回这里就是拿掉（拖着停在上面时盖一层“放到这里：从轨道上拿掉”）。
## 卡片在 %Cards 里（画面摆的）。卡片的 mouse_filter 是 Pass，拖着停在卡片上也会找到这里。

signal block_returned(p: Placement)

@onready var _hint: Control = %ReturnHint

var _mouse := Vector2(-1, -1)


func _can_drop_data(_at: Vector2, data: Variant) -> bool:
	var ok: bool = data is Dictionary and (data as Dictionary).get("kind") == &"block"
	_hint.visible = ok
	if ok:
		var preview: Variant = (data as Dictionary).get("preview")
		if is_instance_valid(preview):
			(preview as Control).visible = true
	return ok


func _drop_data(_at: Vector2, data: Variant) -> void:
	_hint.visible = false
	block_returned.emit((data as Dictionary)["placement"])


func hint_shown() -> bool:
	return _hint.visible


func _input(event: InputEvent) -> void:
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	if motion and _hint.visible and not get_global_rect().has_point(motion.position):
		_hint.visible = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END and is_node_ready():
		_hint.visible = false
