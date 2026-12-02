class_name RuleData
extends Resource
## 编排的规则：什么叠什么、什么接什么、什么放在哪一段，加分还是扣分（points 正的加、负的扣）。一条规则一个 .tres，在 data/rules/。
## 三类（group()）：
## - 叠（STACK）：同一段（Tracklist 的一列）里同时响着的 Clip。这一段放完时结算。
## - 接（CHAIN）：前一段接后一段。后一段开始的那一下结算（LEADS_NOWHERE 的 clip 放在最后一段时，在最后一段放完时结算）。
## - 位置（PLACE）：某一种段落（前奏、铺垫、高潮、尾声）里放了什么。这一段放完时结算。
## 怎么算在 scripts/core/scorer.gd（_hit）；说明文字由 describe() 按参数写，改了参数不用另外改字。

enum Group { STACK, CHAIN, PLACE }

enum Kind {
	DRUM_CLASH,     ## 叠：同一段里两个合不来的鼓（每一对算一次）。合不来按什么算是可切的规则（Scorer.Rulebook.drum_by）
	CROWD,          ## 叠：同一段里 part 有 2 个以上（每多一个算一次）
	LOCK,           ## 叠：同一段里有 part 和 part2，而且风格一样
	FLOW,           ## 接：同一轨前后两段的 Clip 风格一样（每一轨算一次）
	DETONATE,       ## 接：前一段有放东西、但没有 part，后一段 part 和 part2 一起进来
	TRANSITION,     ## 接：前后两段的鼓合不来（整套换掉），前后有 part（Pad）垫着
	HARD_CUT,       ## 接：前后两段的鼓合不来（整套换掉），前后都没有 part（Pad）
	DEAD_AIR,       ## 接：中间空了一整段（前面、后面都有放东西）
	LEADS_NOWHERE,  ## 接：前一段有 clip，后一段没有 part；clip 放在最后一段也算
	ONLY,           ## 位置：section 段里只有 parts 里的音部（至少一个）
	HAS_CLIP,       ## 位置：section 段里有 clip
	HAS_PART,       ## 位置：section 段里有 part
	LACKS_PART,     ## 位置：section 段里没有 part
	CROWDED,        ## 位置：section 段里放了 count 个以上
	FEWER_THAN,     ## 位置：section 段的 Clip 比 section2 段少（至少一个）
	MORE_THAN,      ## 位置：section 段的 Clip 比 section2 段多（section2 至少一个）
}

const GROUP_TITLES := {Group.STACK: "叠", Group.CHAIN: "接", Group.PLACE: "位置"}

@export var id: StringName
@export var title: String
@export var kind: Kind = Kind.DRUM_CLASH
## 加几分（负的是扣分）。
@export var points: int = 10
## 规则表里的顺序（同一类里）。
@export var order: int = 0
## 当 Technic 时唱片上的图（方形、铺满，shader 裁成圆；ui/technic_art/）。没有就是纯色圆标 + 名字的头一个字。
@export var art: Texture2D

@export_group("参数")
## 音部 id（CROWD、LOCK、DETONATE 前一段没有而后一段要有的音部、TRANSITION / HARD_CUT 垫着的音部、
## LEADS_NOWHERE 后面要有的音部、HAS_PART、LACKS_PART）。
@export var part: StringName
## LOCK、DETONATE 的另一个音部。
@export var part2: StringName
## Clip id（LEADS_NOWHERE、HAS_CLIP）。
@export var clip: StringName
## 段落种类（位置类：哪一种段落；SectionData.kind）。
@export var section: StringName
## FEWER_THAN / MORE_THAN 拿来比的段落种类。
@export var section2: StringName
## ONLY：只能有哪些音部。
@export var parts: Array[StringName] = []
## CROWDED：几个以上。
@export var count: int = 4


func group() -> Group:
	match kind:
		Kind.DRUM_CLASH, Kind.CROWD, Kind.LOCK:
			return Group.STACK
		Kind.FLOW, Kind.DETONATE, Kind.TRANSITION, Kind.HARD_CUT, Kind.DEAD_AIR, Kind.LEADS_NOWHERE:
			return Group.CHAIN
	return Group.PLACE


func is_penalty() -> bool:
	return points < 0


## 规则写成一句。drum_by：鼓合不来按什么算（&"groove" / &"genre" / &"any"）。
func describe(drum_by: StringName = &"groove") -> String:
	match kind:
		Kind.DRUM_CLASH:
			match drum_by:
				&"genre":
					return "同一段里两个风格不同的鼓"
				&"any":
					return "同一段里叠了两个鼓"
			return "同一段里两个节奏型不同的鼓"
		Kind.CROWD:
			return "同一段里 %s 不止一个" % _part(part)
		Kind.LOCK:
			return "同一段里 %s 和 %s 同风格" % [_part(part), _part(part2)]
		Kind.FLOW:
			return "同一轨前后两段同风格"
		Kind.DETONATE:
			return "没有 %s 的一段之后，%s 和 %s 一起进来" % [_part(part), _part(part), _part(part2)]
		Kind.TRANSITION:
			return "换了合不来的鼓，前后有 %s 过渡" % _part(part)
		Kind.HARD_CUT:
			return "换了合不来的鼓，前后没有 %s" % _part(part)
		Kind.DEAD_AIR:
			return "中间空了一整段"
		Kind.LEADS_NOWHERE:
			return "%s的下一段没有 %s" % [_clip(clip), _part(part)]
		Kind.ONLY:
			var names: PackedStringArray = []
			for p: StringName in parts:
				names.append(_part(p))
			return "%s只有 %s" % [_section(section), "、".join(names)]
		Kind.HAS_CLIP:
			return "%s里放了%s" % [_section(section), _clip(clip)]
		Kind.HAS_PART:
			return "%s里有 %s" % [_section(section), _part(part)]
		Kind.LACKS_PART:
			return "%s里没有 %s" % [_section(section), _part(part)]
		Kind.CROWDED:
			return "%s放了 %d 个以上" % [_section(section), count]
		Kind.FEWER_THAN:
			return "%s比%s少" % [_section(section), _section(section2)]
		Kind.MORE_THAN:
			return "%s比%s多" % [_section(section), _section(section2)]
	return ""


## 加减的分写成“+20”“−30”（减号用 −）。
static func points_text(n: int) -> String:
	if n > 0:
		return "+%d" % n
	if n < 0:
		return "−%d" % -n
	return "0"


static func _part(id: StringName) -> String:
	return Catalog.part_title(id)


static func _section(kind_id: StringName) -> String:
	return SectionData.title_of(kind_id)


static func _clip(clip_id: StringName) -> String:
	var path: String = "res://data/clips/%s.tres" % clip_id
	if ResourceLoader.exists(path):
		var c: ClipData = load(path) as ClipData
		if c:
			return c.title
	return str(clip_id)
