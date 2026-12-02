class_name ClipData
extends Resource
## 一个 Clip（一段 Loop）：音部、风格、每响一小节给几分、特效、声音、价钱。长度一律 4 小节（BARS），正好占 Tracklist 的一格（一段）。
## 一个 Clip 一个 .tres，在 data/clips/。特效怎么算在 scripts/core/scorer.gd；说明文字由 describe() 按数值写，改了数不用另外改字。

## 每个 Clip 都是 4 小节：Tracklist 一格就是一段（4 小节）。
const BARS := 4

## 鼓的节奏型（groove）→ 名字。“鼓打架”默认按节奏型算：节奏型不一样的两个鼓叠在一起就打架。
const GROOVES := {&"four": "四拍", &"break": "碎拍", &"half": "半拍"}

enum Effect {
	NONE,        ## 没有特效
	PER_PART,    ## 同一段里每多 1 个 effect_part 的 Clip（不算自己）：每小节 +amount
	PER_GENRE,   ## 同一段里每多 1 个 effect_genre 风格的 Clip（不算自己）：每小节 +amount
	WITH_PART,   ## 同一段里有 effect_part 的 Clip（不算自己）：每小节 +amount
	ALONE,       ## 同一段里没有别的同音部 Clip：每小节 +amount
	IN_SECTION,  ## 在 effect_section 那种段落里：自己的分 ×amount
	GLUE,        ## 同一段里别的 Clip 每小节各 +amount
	CHANCE,      ## 有 chance 的机率：这一段 ×amount
	NEXT,        ## 下一段 ×amount
}

@export var id: StringName
@export var title: String
## 音部 id（data/parts/）。
@export var part: StringName
## 风格 id（data/genres/）。
@export var genre: StringName
## 鼓的节奏型（GROOVES 里的 id：four / break / half）；不是鼓的空着。
@export var groove: StringName
## 每响一小节给几分（基础分）。
@export var value: int = 1

@export_group("特效")
@export var effect: Effect = Effect.NONE
@export var amount: float = 0.0
## CHANCE 的机率（0–1）。
@export_range(0.0, 1.0, 0.01) var chance: float = 0.0
## PER_PART / WITH_PART 看哪个音部。
@export var effect_part: StringName
## PER_GENRE 看哪个风格。
@export var effect_genre: StringName
## IN_SECTION 看哪种段落（SectionData.kind：intro / build / drop / break / outro）。
@export var effect_section: StringName

@export_group("叠")
## 特例：能和这些 Clip（id）叠在同一段，不算打架（低音打架、旋律打架、鼓打架都不算）。
## 同音部叠在一起一般要扣分（用户定的）；只给真的叠得好听的（音域、节奏错开）开特例。写在一边就够（Scorer.stacks_ok 两边都看），
## 两边都写 tooltip 两边都会提。
@export var stacks_with: Array[StringName] = []

@export_group("声音")
## Synthwave、LevelData.BPM、A 小调（tools/render_clips.py 做的）：4 小节的本体 + 1 小节的尾巴（Mixdown 叠到下一段上）。
## 不是 oneshot：本体是 4 小节的 Loop（和弦 Am9–Fmaj9–Dm9–E7sus4→E7♭9），第 b 小节放 Loop 的第 b % 4 小节，放在哪都对得上和弦。
## oneshot（效果类）：本体 4 小节，从 Clip 开头放起。
@export var audio: AudioStreamWAV
@export var oneshot: bool = false

@export_group("商店")
@export var price: int = 0
@export_enum("普通", "少见", "稀有", "传说") var rarity: int = 0


## 特效的说明。没有特效返回空字符串。
func describe() -> String:
	match effect:
		Effect.PER_PART:
			return "同一段每多 1 个 %s：每小节 +%s" % [Catalog.part_title(effect_part), _num(amount)]
		Effect.PER_GENRE:
			return "同一段每多 1 个 %s：每小节 +%s" % [Catalog.genre_title(effect_genre), _num(amount)]
		Effect.WITH_PART:
			return "同一段有 %s：每小节 +%s" % [Catalog.part_title(effect_part), _num(amount)]
		Effect.ALONE:
			return "同一段没有别的 %s：每小节 +%s" % [Catalog.part_title(part), _num(amount)]
		Effect.IN_SECTION:
			return "放在%s：自己的分 ×%s" % [SectionData.title_of(effect_section), _num(amount)]
		Effect.GLUE:
			return "同一段的其他 Clip 每小节各 +%s" % _num(amount)
		Effect.CHANCE:
			return "%d%% 机率：这一段 ×%s" % [roundi(chance * 100.0), _num(amount)]
		Effect.NEXT:
			return "下一段 ×%s" % _num(amount)
	return ""


## 特例的说明（能和哪几张叠）。没有返回空字符串。
func stack_text() -> String:
	var names: PackedStringArray = []
	for id: StringName in stacks_with:
		var path: String = "res://data/clips/%s.tres" % id
		var other: ClipData = load(path) as ClipData if ResourceLoader.exists(path) else null
		names.append(other.title if other else str(id))
	if names.is_empty():
		return ""
	return "能和%s叠在一起，不算打架" % "、".join(names)


## 鼓的节奏型的名字（不是鼓返回空字符串）。
func groove_title() -> String:
	return GROOVES.get(groove, "")


## 一小节放 Loop 的第几小节（bar 是轨道上的第几小节，0 起；start 是 Clip 从第几小节起）。
func audio_bar(bar: int, start: int) -> int:
	return bar - start if oneshot else bar


static func _num(x: float) -> String:
	return str(snappedf(x, 0.01)).trim_suffix(".0")
