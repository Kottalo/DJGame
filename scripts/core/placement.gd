class_name Placement
extends RefCounted
## Tracklist 上的一个 Clip：哪个 Clip、第几轨、第几段（Tracklist 的第几列；都从 0 数）。一段 4 小节，一格放一个。
## card 是唱片箱里的第几张（“一场只能放一次”时，用来标哪张卡用掉了）。

var clip: ClipData
var track: int = 0
var slot: int = 0
var card: int = -1
## 从第几小节起（= slot × 4）。
var start: int:
	get:
		return slot * ClipData.BARS


func _init(p_clip: ClipData = null, p_track: int = 0, p_slot: int = 0, p_card: int = -1) -> void:
	clip = p_clip
	track = p_track
	slot = p_slot
	card = p_card


## 放完以后的那一小节（不含）。
func end() -> int:
	return start + ClipData.BARS


func covers(bar: int) -> bool:
	return bar >= start and bar < end()
