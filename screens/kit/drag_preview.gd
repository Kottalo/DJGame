class_name DragPreview
extends Control
## 拖着走的那张 Clip（跟着鼠标）。节点在 drag_preview.tscn（里面是一个 ClipBlock）。
## Godot 把拖着的东西的左上角放在鼠标上，所以里面的 Clip 往回挪 grab（鼠标离 Clip 左上角多远），看着就是手里拿着它。
## 拖到格子上时格子把它藏起来，换成吸在格子里的落点框；离开格子再露出来。


func setup(clip: ClipData, start: int, grab: Vector2) -> void:
	var block: ClipBlock = %Block
	block.size = StudioGrid.slot_rect(0, 0).size
	block.position = -grab
	block.show_clip(clip, start, Game.level.bpm if Game.level else 140)
