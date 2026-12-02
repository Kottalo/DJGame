class_name Arrangement
extends RefCounted
## 编排：Tracklist（几轨 × 几段）的每一格放了哪个 Clip。一格放一个，摆、挪、拿掉都走这里，变了发 changed。
## 挪到有 Clip 的格子：两个互换位置。

signal changed

var level: LevelData
var placements: Array[Placement] = []


func _init(p_level: LevelData = null) -> void:
	level = p_level


func in_range(track: int, slot: int) -> bool:
	return track >= 0 and track < level.tracks and slot >= 0 and slot < level.slots()


## 这一格能不能放新的：在 Tracklist 里，而且空着。
func can_place(track: int, slot: int) -> bool:
	return in_range(track, slot) and at(track, slot) == null


## 放一个。放不下返回 null。
func place(clip: ClipData, track: int, slot: int, card: int = -1) -> Placement:
	if not can_place(track, slot):
		return null
	var p := Placement.new(clip, track, slot, card)
	placements.append(p)
	changed.emit()
	return p


## 挪到别的格子；那一格有 Clip 的话两个互换。出界返回 false。
func move(p: Placement, track: int, slot: int) -> bool:
	if not in_range(track, slot) or not placements.has(p):
		return false
	if p.track == track and p.slot == slot:
		return true
	var other: Placement = at(track, slot)
	if other:
		other.track = p.track
		other.slot = p.slot
	p.track = track
	p.slot = slot
	changed.emit()
	return true


func remove(p: Placement) -> void:
	if placements.has(p):
		placements.erase(p)
		changed.emit()


func clear() -> void:
	if placements.is_empty():
		return
	placements.clear()
	changed.emit()


func is_empty() -> bool:
	return placements.is_empty()


## 第 track 轨第 slot 段的 Clip（没有返回 null）。
func at(track: int, slot: int) -> Placement:
	for p: Placement in placements:
		if p.track == track and p.slot == slot:
			return p
	return null


## 第 slot 段的 Clip，按轨道从上到下。
func column(slot: int) -> Array[Placement]:
	return Scorer.column(placements, slot)


## 第 bar 小节里在响的 Clip，按轨道从上到下。
func playing_at(bar: int) -> Array[Placement]:
	return column(bar / ClipData.BARS)


## 唱片箱里的第 card 张放了几次。
func card_uses(card: int) -> int:
	var n: int = 0
	for p: Placement in placements:
		if p.card == card:
			n += 1
	return n


## 这一段的要求达成了没有（这一段里有一个 Clip 合要求就算）。没有要求的段落返回 true。
func section_met(section: SectionData) -> bool:
	return Scorer.section_met(section, placements)
