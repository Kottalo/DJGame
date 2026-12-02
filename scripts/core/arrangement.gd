class_name Arrangement
extends RefCounted
## 编排：Tracklist 上摆了哪些 Clip。摆、挪、拿掉都走这里（查放不放得下），变了发 changed。

signal changed

var level: LevelData
var placements: Array[Placement] = []


func _init(p_level: LevelData = null) -> void:
	level = p_level


## 放得下吗：不出界、不和同一轨的别的 Clip 重叠。ignore：挪的时候不算它自己。
func can_place(clip: ClipData, track: int, start: int, ignore: Placement = null) -> bool:
	if track < 0 or track >= level.tracks or start < 0 or start + clip.bars > level.bars:
		return false
	for p: Placement in placements:
		if p != ignore and p.overlaps(track, start, clip.bars):
			return false
	return true


## 把起点夹进轨道里：拖到最后几小节时往回靠，不算放不下。
func clamp_start(clip: ClipData, start: int) -> int:
	return clampi(start, 0, maxi(0, level.bars - clip.bars))


## 放一个。放不下返回 null。
func place(clip: ClipData, track: int, start: int, card: int = -1) -> Placement:
	if not can_place(clip, track, start):
		return null
	var p := Placement.new(clip, track, start, card)
	placements.append(p)
	changed.emit()
	return p


## 挪到别处。放不下就不动，返回 false。
func move(p: Placement, track: int, start: int) -> bool:
	if not can_place(p.clip, track, start, p):
		return false
	p.track = track
	p.start = start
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


## 第 track 轨第 bar 小节上的 Clip（没有返回 null）。
func at(track: int, bar: int) -> Placement:
	for p: Placement in placements:
		if p.track == track and p.covers(bar):
			return p
	return null


## 第 bar 小节里在响的 Clip，按轨道从上到下。
func playing_at(bar: int) -> Array[Placement]:
	var out: Array[Placement] = []
	for p: Placement in placements:
		if p.covers(bar):
			out.append(p)
	out.sort_custom(func(a: Placement, b: Placement) -> bool: return a.track < b.track)
	return out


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
