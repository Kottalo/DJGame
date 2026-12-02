class_name Scorer
extends RefCounted
## 演出的结算（不依赖节点：画面和自测都直接调）。按“演奏”时一次算完，画面跟着进度放出来。
## Tracklist 是几轨 × 几段（一段 4 小节，一格放一个 Clip），一段里响着的 Clip 不变，所以按段算：
## - 每小节：这一段的 Clip 各给基础分（加上特效），加起来是这一段一小节的分（base）。放完一小节进一次。
## - 一段开始的那一下：“接”的规则（前一段接这一段）结算。
## - 一段放完：音乐分 = base × 4 × (1 + 组合加成%) × 倍数（升调、机率），四舍五入，比 base × 4 多出来的这时候进；
##   “叠”和“位置”的规则结算；有要求的段落，达成 → 这一段的分（音乐分 + 规则的分）+bonus%，没达成 → −penalty%（不到 0 按 0 算）。
## 扣分的规则按 Rulebook.penalty_scale 放大缩小。机率类的特效用 seed 定好的随机数：同一个编排、同一个 seed，结果一样。
## 规则的参数和说明在 RuleData（data/rules/），这里是每一种规则怎么判（_entry_hit、_end_hit）。

const DRUM := &"drum"


## 结算用的东西：组合、规则，和还没定的开关（调试面板里切）。
class Rulebook:
	extends RefCounted
	var combos: Array[ComboData] = []
	var rules: Array[RuleData] = []
	## 两个鼓合不合得来按什么算：&"groove"（节奏型不一样就打架）、&"genre"（风格不一样）、&"any"（任何两个不一样的鼓）。
	var drum_by: StringName = &"groove"
	## 扣分的倍数（加分不变）。
	var penalty_scale: float = 1.0

	func _init(p_combos: Array[ComboData] = [], p_rules: Array[RuleData] = [], p_drum_by: StringName = &"groove", p_scale: float = 1.0) -> void:
		combos = p_combos
		rules = p_rules
		drum_by = p_drum_by
		penalty_scale = p_scale


## 一个 Clip 在一段里每小节给的分。
class ClipScore:
	extends RefCounted
	var placement: Placement
	var value: int = 0


## 一条规则在一段里算到了。
class RuleHit:
	extends RefCounted
	var rule: RuleData
	## 算了几次（两对鼓打架：2）。
	var count: int = 0
	## 加减的分（已经乘过次数和扣分倍数）。
	var points: int = 0
	## 牵涉到哪些 Clip（画面上闪一下、抖一下）。
	var placements: Array[Placement] = []

	func _init(p_rule: RuleData = null) -> void:
		rule = p_rule

	## 多算一次（times 次），记下牵涉到的 Clip（不重复记）。
	func add(list: Array, times: int = 1) -> RuleHit:
		count += times
		for p: Placement in list:
			if not placements.has(p):
				placements.append(p)
		return self

	## “鼓打架”“顺接 ×2”。
	func title() -> String:
		return rule.title if count <= 1 else "%s ×%d" % [rule.title, count]


## 一段的结算。
class SegmentResult:
	extends RefCounted
	var slot: int = 0
	var section: SectionData
	var clips: Array[ClipScore] = []
	## 一小节的分（Clip 的分加起来）。
	var base: int = 0
	## 最好的音部组合（没有就是 null）。
	var combo: ComboData
	## 同风格组合（没有就是 null）。
	var genre_combo: ComboData
	## 组合加成加起来（百分比）。
	var bonus: int = 0
	## 这一段的倍数（升调、机率）。
	var mult: float = 1.0
	## 触发了什么倍数（“升调 ×2”），画面上飘出来。
	var notes: PackedStringArray = []
	## 音乐分：base × 4 × (1 + bonus%) × mult。
	var music: int = 0
	## 接进这一段的规则（这一段开始时结算）。
	var entry: Array[RuleHit] = []
	## 叠、位置的规则（这一段放完时结算）。
	var hits: Array[RuleHit] = []
	## 段落的要求达成了没有（没有要求是 true）。
	var met: bool = true
	## 段落要求加的 / 扣的（没有要求是 0）。
	var need_delta: int = 0
	var total: int = 0

	## 四小节的基础分（一小节一小节进的那些）。
	func bars_base() -> int:
		return base * ClipData.BARS

	## 一段放完时，组合和倍数多出来的分。
	func extra() -> int:
		return music - bars_base()

	func entry_points() -> int:
		return Scorer.sum_points(entry)

	func hit_points() -> int:
		return Scorer.sum_points(hits)

	func rule_points() -> int:
		return entry_points() + hit_points()

	func all_hits() -> Array[RuleHit]:
		var out: Array[RuleHit] = entry.duplicate()
		out.append_array(hits)
		return out


class Result:
	extends RefCounted
	var segments: Array[SegmentResult] = []
	var total: int = 0

	## 音乐分加起来（Clip、组合、倍数）。
	func music() -> int:
		var n: int = 0
		for s: SegmentResult in segments:
			n += s.music
		return n

	## 规则的分加起来：sign > 0 只算加分的，< 0 只算扣分的，0 都算。
	func rules(sign: int = 0) -> int:
		var n: int = 0
		for s: SegmentResult in segments:
			for h: RuleHit in s.all_hits():
				if sign == 0 or signi(h.points) == sign:
					n += h.points
		return n


static func evaluate(level: LevelData, placements: Array[Placement], book: Rulebook, seed: int = 0, chance: bool = true) -> Result:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var cols: Array = columns(level, placements)
	# 升调这类：下一段 ×N（先记下来，算到那一段时乘上）
	var later: Dictionary = {}   # 段 → [[倍数, 说明], ...]
	for p: Placement in placements:
		if p.clip.effect == ClipData.Effect.NEXT and p.slot + 1 < level.slots():
			if not later.has(p.slot + 1):
				later[p.slot + 1] = []
			later[p.slot + 1].append([p.clip.amount, "%s ×%s" % [p.clip.title, ClipData._num(p.clip.amount)]])
	var result := Result.new()
	for slot: int in level.slots():
		var seg: SegmentResult = _segment(level, cols, slot, book, rng, later.get(slot, []), chance)
		result.segments.append(seg)
		result.total += seg.total
	return result


## 每一段的 Clip（按段排，每段里按轨道从上到下）。
static func columns(level: LevelData, placements: Array[Placement]) -> Array:
	var cols: Array = []
	for slot: int in level.slots():
		cols.append(column(placements, slot))
	return cols


## 第 slot 段的 Clip，按轨道从上到下。
static func column(placements: Array[Placement], slot: int) -> Array[Placement]:
	var out: Array[Placement] = []
	for p: Placement in placements:
		if p.slot == slot:
			out.append(p)
	out.sort_custom(func(a: Placement, b: Placement) -> bool: return a.track < b.track)
	return out


## 一段的要求达成了没有：这一段里有一个 Clip 合要求就算。没有要求的段落返回 true。
static func section_met(section: SectionData, placements: Array[Placement]) -> bool:
	if not section.has_need():
		return true
	for p: Placement in placements:
		if p.slot == section.slot() and section.accepts(p.clip):
			return true
	return false


## 只算组合（编排时的预览也用）：返回 [最好的音部组合, 同风格组合]，没有的是 null。
static func combos_at(active: Array[Placement], combos: Array[ComboData]) -> Array[ComboData]:
	var part_counts: Dictionary = _counts(active, &"part")
	var genre_counts: Dictionary = _counts(active, &"genre")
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


## 两个鼓合不来吗。同一个 Clip 不算（一样的 Loop 叠在一起只是更响）。
static func drums_clash(a: ClipData, b: ClipData, by: StringName) -> bool:
	if a.id == b.id or stacks_ok(a, b):
		return false
	match by:
		&"genre":
			return a.genre != b.genre
		&"any":
			return true
	return a.groove != b.groove


## 两张 Clip 是不是特例：能叠在同一段、不算打架（ClipData.stacks_with，哪一边写了都算）。
static func stacks_ok(a: ClipData, b: ClipData) -> bool:
	return a.stacks_with.has(b.id) or b.stacks_with.has(a.id)


## 同一段里同音部的几张，最多有几张两两都是特例（能一起叠）。一段最多 4 张，挨个组合试。
static func largest_stack(list: Array[Placement]) -> int:
	var n: int = list.size()
	var best: int = mini(n, 1)
	for mask: int in range(1, 1 << n):
		var picked: Array[Placement] = []
		for i: int in n:
			if mask & (1 << i):
				picked.append(list[i])
		if picked.size() <= best:
			continue
		var ok: bool = true
		for i: int in picked.size():
			for j: int in range(i + 1, picked.size()):
				ok = ok and stacks_ok(picked[i].clip, picked[j].clip)
		if ok:
			best = picked.size()
	return best


## 前一段到这一段，鼓整套换成合不来的了吗（两段都有鼓，而且前后没有一对合得来）。
static func drums_switch(prev: Array[Placement], cur: Array[Placement], by: StringName) -> bool:
	var a: Array[Placement] = _of_part(prev, DRUM)
	var b: Array[Placement] = _of_part(cur, DRUM)
	if a.is_empty() or b.is_empty():
		return false
	for x: Placement in a:
		for y: Placement in b:
			if not drums_clash(x.clip, y.clip, by):
				return false
	return true


static func sum_points(hits: Array[RuleHit]) -> int:
	var n: int = 0
	for h: RuleHit in hits:
		n += h.points
	return n


# ---------------------------------------------------------------- 一段

static func _segment(level: LevelData, cols: Array, slot: int, book: Rulebook, rng: RandomNumberGenerator,
		later: Array, chance: bool) -> SegmentResult:
	var seg := SegmentResult.new()
	seg.slot = slot
	seg.section = level.section_of(slot)
	var active: Array[Placement] = cols[slot]
	var part_counts: Dictionary = _counts(active, &"part")
	var genre_counts: Dictionary = _counts(active, &"genre")
	var glue: float = 0.0
	for p: Placement in active:
		if p.clip.effect == ClipData.Effect.GLUE:
			glue += p.clip.amount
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
				if seg.section and StringName(seg.section.kind) == c.effect_section:
					v *= c.amount
		# 别的 Clip 的“各 +N”（自己的不算）
		v += glue - (c.amount if c.effect == ClipData.Effect.GLUE else 0.0)
		var cs := ClipScore.new()
		cs.placement = p
		cs.value = roundi(v)
		seg.clips.append(cs)
		seg.base += cs.value
	for p: Placement in active:
		if p.clip.effect == ClipData.Effect.CHANCE and chance and rng.randf() < p.clip.chance:
			seg.mult *= p.clip.amount
			seg.notes.append("%s ×%s" % [p.clip.title, ClipData._num(p.clip.amount)])
	for item: Array in later:
		seg.mult *= float(item[0])
		seg.notes.append(item[1])
	var found: Array[ComboData] = combos_at(active, book.combos)
	seg.combo = found[0]
	seg.genre_combo = found[1]
	seg.bonus = (seg.combo.bonus if seg.combo else 0) + (seg.genre_combo.bonus if seg.genre_combo else 0)
	seg.music = roundi(seg.bars_base() * (1.0 + seg.bonus / 100.0) * seg.mult)
	for rule: RuleData in book.rules:
		var entry: RuleHit = _entry_hit(rule, level, cols, slot, book)
		if entry:
			seg.entry.append(_scored(entry, book))
		var hit: RuleHit = _end_hit(rule, level, cols, slot, book)
		if hit:
			seg.hits.append(_scored(hit, book))
	var sub: int = seg.music + seg.rule_points()
	if seg.section and seg.section.has_need():
		seg.met = section_met(seg.section, active)
		var pct: int = seg.section.bonus if seg.met else -seg.section.penalty
		seg.need_delta = roundi(maxi(sub, 0) * pct / 100.0)
	seg.total = sub + seg.need_delta
	return seg


static func _scored(hit: RuleHit, book: Rulebook) -> RuleHit:
	var raw: int = hit.rule.points * hit.count
	hit.points = roundi(raw * book.penalty_scale) if raw < 0 else raw
	return hit


# ---------------------------------------------------------------- 规则

## “接”的规则：前一段（slot − 1）接这一段（slot），这一段开始的那一下结算。没算到返回 null。
static func _entry_hit(rule: RuleData, level: LevelData, cols: Array, slot: int, book: Rulebook) -> RuleHit:
	if slot <= 0 or rule.group() != RuleData.Group.CHAIN:
		return null
	var prev: Array[Placement] = cols[slot - 1]
	var cur: Array[Placement] = cols[slot]
	match rule.kind:
		RuleData.Kind.FLOW:
			var hit := RuleHit.new(rule)
			for p: Placement in cur:
				for q: Placement in prev:
					if q.track == p.track and q.clip.genre == p.clip.genre:
						hit.add([q, p])
			return hit if hit.count > 0 else null
		RuleData.Kind.DETONATE:
			var a: Placement = _find_clip(prev, rule.clip)
			var b: Placement = _find_clip(cur, rule.clip2)
			if a and b:
				return RuleHit.new(rule).add([a, b])
		RuleData.Kind.TRANSITION, RuleData.Kind.HARD_CUT:
			if not drums_switch(prev, cur, book.drum_by):
				return null
			var pads: Array[Placement] = _of_part(prev, rule.part)
			pads.append_array(_of_part(cur, rule.part))
			if pads.is_empty() == (rule.kind == RuleData.Kind.TRANSITION):
				return null
			var involved: Array[Placement] = _of_part(prev, DRUM)
			involved.append_array(_of_part(cur, DRUM))
			involved.append_array(pads)
			return RuleHit.new(rule).add(involved)
		RuleData.Kind.DEAD_AIR:
			if not cur.is_empty():
				return null
			var before: bool = false
			for i: int in slot:
				before = before or not (cols[i] as Array).is_empty()
			var after: bool = false
			for i: int in range(slot + 1, level.slots()):
				after = after or not (cols[i] as Array).is_empty()
			if before and after:
				return RuleHit.new(rule).add([])
		RuleData.Kind.LEADS_NOWHERE:
			var a: Placement = _find_clip(prev, rule.clip)
			if a and _of_part(cur, rule.part).is_empty():
				return RuleHit.new(rule).add([a])
	return null


## “叠”“位置”的规则（和放在最后一段的“落空”）：这一段放完时结算。没算到返回 null。
static func _end_hit(rule: RuleData, level: LevelData, cols: Array, slot: int, book: Rulebook) -> RuleHit:
	var cur: Array[Placement] = cols[slot]
	var section: SectionData = level.section_of(slot)
	if rule.group() == RuleData.Group.PLACE and (section == null or StringName(section.kind) != rule.section):
		return null
	match rule.kind:
		RuleData.Kind.DRUM_CLASH:
			var drums: Array[Placement] = _of_part(cur, DRUM)
			var hit := RuleHit.new(rule)
			for i: int in drums.size():
				for j: int in range(i + 1, drums.size()):
					if drums_clash(drums[i].clip, drums[j].clip, book.drum_by):
						hit.add([drums[i], drums[j]])
			return hit if hit.count > 0 else null
		RuleData.Kind.CROWD:
			# 多出来的：除了能一起叠的那几张（特例），每多一张算一次
			var those: Array[Placement] = _of_part(cur, rule.part)
			var extra: int = those.size() - largest_stack(those)
			if extra > 0:
				return RuleHit.new(rule).add(those, extra)
		RuleData.Kind.LOCK:
			for a: Placement in _of_part(cur, rule.part):
				for b: Placement in _of_part(cur, rule.part2):
					if a != b and a.clip.genre == b.clip.genre:
						return RuleHit.new(rule).add([a, b])
		RuleData.Kind.LEADS_NOWHERE:
			var a: Placement = _find_clip(cur, rule.clip)
			if a and slot == level.slots() - 1:
				return RuleHit.new(rule).add([a])
		RuleData.Kind.ONLY:
			if cur.is_empty():
				return null
			for p: Placement in cur:
				if not rule.parts.has(p.clip.part):
					return null
			return RuleHit.new(rule).add(cur)
		RuleData.Kind.HAS_CLIP:
			var a: Placement = _find_clip(cur, rule.clip)
			if a:
				return RuleHit.new(rule).add([a])
		RuleData.Kind.HAS_PART:
			var those: Array[Placement] = _of_part(cur, rule.part)
			if not those.is_empty():
				return RuleHit.new(rule).add(those)
		RuleData.Kind.LACKS_PART:
			if _of_part(cur, rule.part).is_empty():
				return RuleHit.new(rule).add([])
		RuleData.Kind.CROWDED:
			if cur.size() >= rule.count:
				return RuleHit.new(rule).add(cur)
		RuleData.Kind.FEWER_THAN:
			var other: int = _slot_of_kind(level, rule.section2)
			if other >= 0 and other != slot and not cur.is_empty() and cur.size() < (cols[other] as Array).size():
				return RuleHit.new(rule).add(cur)
	return null


# ---------------------------------------------------------------- 小工具

static func _counts(active: Array[Placement], field: StringName) -> Dictionary:
	var out: Dictionary = {}
	for p: Placement in active:
		var key: StringName = p.clip.get(field)
		out[key] = int(out.get(key, 0)) + 1
	return out


static func _of_part(list: Array, part: StringName) -> Array[Placement]:
	var out: Array[Placement] = []
	for p: Placement in list:
		if p.clip.part == part:
			out.append(p)
	return out


static func _find_clip(list: Array, clip_id: StringName) -> Placement:
	for p: Placement in list:
		if p.clip.id == clip_id:
			return p
	return null


static func _slot_of_kind(level: LevelData, kind_id: StringName) -> int:
	for slot: int in level.slots():
		var s: SectionData = level.section_of(slot)
		if s and StringName(s.kind) == kind_id:
			return slot
	return -1
