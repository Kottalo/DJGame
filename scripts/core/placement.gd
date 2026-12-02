class_name Placement
extends RefCounted
## 轨道上的一个 Clip：哪个 Clip、第几轨、从第几小节起（都从 0 数）。
## card 是唱片箱里的第几张（“一场只能放一次”时，用来标哪张卡用掉了）。

var clip: ClipData
var track: int = 0
var start: int = 0
var card: int = -1


func _init(p_clip: ClipData = null, p_track: int = 0, p_start: int = 0, p_card: int = -1) -> void:
	clip = p_clip
	track = p_track
	start = p_start
	card = p_card


## 放完以后的那一小节（不含）。
func end() -> int:
	return start + clip.bars


func covers(bar: int) -> bool:
	return bar >= start and bar < end()


## 和“第 p_track 轨、从 p_start 起、p_length 小节”重叠吗。
func overlaps(p_track: int, p_start: int, p_length: int) -> bool:
	return track == p_track and p_start < end() and start < p_start + p_length
