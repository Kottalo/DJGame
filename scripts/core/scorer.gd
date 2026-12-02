class_name Scorer
extends RefCounted
## 演出的结算（不依赖节点：画面和自测都直接调）。按“演奏”时一次算完，画面按进度一小节一小节放出来。
## - 一小节：每个在响的 Clip 给基础分（加上它的特效），加起来 × (1 + 组合加成%) × 这一小节的倍数（升调、机率），四舍五入。
## - 组合：音部组合只算最好的一个（加成最高的）；“同风格”组合另外叠加。
## - 一段结束：有要求的段落，达成 → 这一段的小节分加起来 +bonus%；没达成 → −penalty%（四舍五入）。
## 机率类的特效用 seed 定好的随机数：同一个编排、同一个 seed，结果一样。


## 一个 Clip 在一小节里给的分。
class ClipScore:
	extends RefCounted
	var placement: Placement
	var value: int = 0


## 一小节的结算。
class BarResult:
	extends RefCounted
	var bar: int = 0
	var clips: Array[ClipScore] = []
	## Clip 的分加起来。
	var base: int = 0
	## 最好的音部组合（没有就是 null）。
	var combo: ComboData
	## 同风格组合（没有就是 null）。
	var genre_combo: ComboData
	## 组合加成加起来（百分比）。
	var bonus: int = 0
	## 这一小节的倍数（升调、机率）。
	var mult: float = 1.0
	## 触发了什么倍数（“升调 ×2”），画面上飘出来。
	var notes: PackedStringArray = []
	var score: int = 0


## 一段的结算。
class SectionResult:
	extends RefCounted
	var section: SectionData
	var met: bool = false
	## 这一段的小节分加起来。
	var sum: int = 0
	## 达成加的 / 没达成扣的（扣的是负数）；没有要求的段落是 0。
	var delta: int = 0


class Result:
	extends RefCounted
	var bars: Array[BarResult] = []
	var sections: Array[SectionResult] = []
	var total: int = 0

	## 结算到第 bar 小节（含）为止的分：小节分 + 已经结束的段落加减的分。演奏时画面上的分数用它。
	func total_until(bar: int, with_sections: bool = true) -> int:
		var sum: int = 0
		for r: BarResult in bars:
			if r.bar <= bar:
				sum += r.score
		if with_sections:
			for s: SectionResult in sections:
				if s.section.end() - 1 <= bar:
					sum += s.delta
		return sum


static func evaluate(level: LevelData, placements: Array[Placement], combos: Array[ComboData], seed: int = 0) -> Result:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var result := Result.new()
	# 升调这类：放完以后的下一小节 ×N（先记下来，算到那一小节时乘上）
	var later: Dictionary = {}   # 小节 → [[倍数, 说明], ...]
	for p: Placement in placements:
		if p.clip.effect == ClipData.Effect.NEXT_BAR and p.end() < level.bars:
			if not later.has(p.end()):
				later[p.end()] = []
			later[p.end()].append([p.clip.amount, "%s ×%s" % [p.clip.title, ClipData._num(p.clip.amount)]])
	var sorted: Array[Placement] = placements.duplicate()
	sorted.sort_custom(func(a: Placement, b: Placement) -> bool: return a.track < b.track or (a.track == b.track and a.start < b.start))
	for bar: int in level.bars:
		result.bars.append(_bar(level, sorted, combos, bar, rng, later.get(bar, [])))
	var total: int = 0
	for r: BarResult in result.bars:
		total += r.score
	for s: SectionData in level.sections:
		var sr := SectionResult.new()
		sr.section = s
		for bar: int in range(s.start, mini(s.end(), level.bars)):
			sr.sum += result.bars[bar].score
		if s.has_need():
			sr.met = section_met(s, placements)
			sr.delta = roundi(sr.sum * s.bonus / 100.0) if sr.met else -roundi(sr.sum * s.penalty / 100.0)
		total += sr.delta
		result.sections.append(sr)
	result.total = total
	return result


## 一段的要求达成了没有：这一段里有一个 Clip 合要求就算。没有要求的段落返回 true。
static func section_met(section: SectionData, placements: Array[Placement]) -> bool:
	if not section.has_need():
		return true
	for p: Placement in placements:
		if section.accepts(p.clip) and p.start < section.end() and section.start < p.end():
			return true
	return false


## 只算组合（编排时的预览用）：返回 [最好的音部组合, 同风格组合]，没有的是 null。
static func combos_at(active: Array[Placement], combos: Array[ComboData]) -> Array[ComboData]:
	var part_counts: Dictionary = {}
	var genre_counts: Dictionary = {}
	for p: Placement in active:
		part_counts[p.clip.part] = int(part_counts.get(p.clip.part, 0)) + 1
		genre_counts[p.clip.genre] = int(genre_counts.get(p.clip.genre, 0)) + 1
	var best: ComboData = null
	var genre_best: ComboData = null
	for c: ComboData in combos:
		if not c.matches(part_counts, genre_counts, active.size()):
			continue
		if c.kind == ComboData.Kind.SAME_GENRE:
			if genre_best == null or c.bonus > genre_best.bonus:
				genre_best = c
		elif best == null or c.bonus > best.bonus:
			best = c
	return [best, genre_best]


static func _bar(level: LevelData, sorted: Array[Placement], combos: Array[ComboData], bar: int,
		rng: RandomNumberGenerator, later: Array) -> BarResult:
	var r := BarResult.new()
	r.bar = bar
	var active: Array[Placement] = []
	for p: Placement in sorted:
		if p.covers(bar):
			active.append(p)
	var part_counts: Dictionary = {}
	var genre_counts: Dictionary = {}
	var glue: float = 0.0
	for p: Placement in active:
		part_counts[p.clip.part] = int(part_counts.get(p.clip.part, 0)) + 1
		genre_counts[p.clip.genre] = int(genre_counts.get(p.clip.genre, 0)) + 1
		if p.clip.effect == ClipData.Effect.GLUE:
			glue += p.clip.amount
	var section: SectionData = level.section_at(bar)
	for p: Placement in active:
		var c: ClipData = p.clip
		var v: float = c.value
		var others_of_part: int = int(part_counts.get(c.effect_part, 0)) - (1 if c.part == c.effect_part else 0)
		match c.effect:
			ClipData.Effect.PER_PART:
				v += c.amount * others_of_part
			ClipData.Effect.PER_GENRE:
				v += c.amount * (int(genre_counts.get(c.effect_genre, 0)) - (1 if c.genre == c.effect_genre else 0))
			ClipData.Effect.WITH_PART:
				if others_of_part > 0:
					v += c.amount
			ClipData.Effect.ALONE:
				if int(part_counts.get(c.part, 0)) <= 1:
					v += c.amount
			ClipData.Effect.IN_SECTION:
				if section and StringName(section.kind) == c.effect_section:
					v *= c.amount
			ClipData.Effect.SECTION_START:
				if section and p.start == bar and bar == section.start:
					v += c.amount
		# 别的 Clip 的“各 +N”（自己的不算）
		v += glue - (c.amount if c.effect == ClipData.Effect.GLUE else 0.0)
		var cs := ClipScore.new()
		cs.placement = p
		cs.value = roundi(v)
		r.clips.append(cs)
		r.base += cs.value
	for p: Placement in active:
		if p.clip.effect == ClipData.Effect.CHANCE_BAR and rng.randf() < p.clip.chance:
			r.mult *= p.clip.amount
			r.notes.append("%s ×%s" % [p.clip.title, ClipData._num(p.clip.amount)])
	for item: Array in later:
		r.mult *= float(item[0])
		r.notes.append(item[1])
	var found: Array[ComboData] = combos_at(active, combos)
	r.combo = found[0]
	r.genre_combo = found[1]
	r.bonus = (r.combo.bonus if r.combo else 0) + (r.genre_combo.bonus if r.genre_combo else 0)
	r.score = roundi(r.base * (1.0 + r.bonus / 100.0) * r.mult)
	return r
