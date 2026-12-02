class_name ClipData
extends Resource
## 一个 Clip（一段 Loop）：音部、风格、长度、每响一小节给几分、特效、声音、价钱。
## 一个 Clip 一个 .tres，在 data/clips/。特效怎么算在 scripts/core/scorer.gd；说明文字由 describe() 按数值写，改了数不用另外改字。

enum Effect {
	NONE,          ## 没有特效
	PER_PART,      ## 同一小节里每多 1 个 effect_part 的 Clip（不算自己）：+amount
	PER_GENRE,     ## 同一小节里每多 1 个 effect_genre 风格的 Clip（不算自己）：+amount
	WITH_PART,     ## 同一小节里有 effect_part 的 Clip（不算自己）：+amount
	ALONE,         ## 同一小节里没有别的同音部 Clip：+amount
	IN_SECTION,    ## 在 effect_section 那种段落里：自己的分 ×amount
	GLUE,          ## 同一小节里别的 Clip 各 +amount
	CHANCE_BAR,    ## 每响一小节，有 chance 的机率：这一小节 ×amount
	NEXT_BAR,      ## 放完以后的下一小节 ×amount
	SECTION_START, ## 从段落的第一小节开始放：那一小节 +amount
}

@export var id: StringName
@export var title: String
## 音部 id（data/parts/）。
@export var part: StringName
## 风格 id（data/genres/）。
@export var genre: StringName
## 长度（小节）。
@export_enum("1:1", "2:2", "4:4", "8:8") var bars: int = 1
## 每响一小节给几分（基础分）。
@export var value: int = 1

@export_group("特效")
@export var effect: Effect = Effect.NONE
@export var amount: float = 0.0
## CHANCE_BAR 的机率（0–1）。
@export_range(0.0, 1.0, 0.01) var chance: float = 0.0
## PER_PART / WITH_PART 看哪个音部。
@export var effect_part: StringName
## PER_GENRE 看哪个风格。
@export var effect_genre: StringName
## IN_SECTION 看哪种段落（SectionData.kind：intro / build / drop / break / outro）。
@export var effect_section: StringName

@export_group("声音")
## 不是 oneshot：4 小节的 Loop（和弦进行 Am–F–C–G），第 b 小节放 Loop 的第 b % 4 小节，放在哪都对得上和弦。
## oneshot（效果类）：Clip 那么长，从 Clip 开头放起。
@export var audio: AudioStreamWAV
@export var oneshot: bool = false

@export_group("商店")
@export var price: int = 0
@export_enum("普通", "少见", "稀有", "传说") var rarity: int = 0


## 特效的说明。没有特效返回空字符串。
func describe() -> String:
	match effect:
		Effect.PER_PART:
			return "同小节每多 1 个 %s：+%s" % [Catalog.part_title(effect_part), _num(amount)]
		Effect.PER_GENRE:
			return "同小节每多 1 个 %s：+%s" % [Catalog.genre_title(effect_genre), _num(amount)]
		Effect.WITH_PART:
			return "同小节有 %s：+%s" % [Catalog.part_title(effect_part), _num(amount)]
		Effect.ALONE:
			return "同小节没有别的 %s：+%s" % [Catalog.part_title(part), _num(amount)]
		Effect.IN_SECTION:
			return "在%s段：×%s" % [SectionData.title_of(effect_section), _num(amount)]
		Effect.GLUE:
			return "同小节的其他 Clip 各 +%s" % _num(amount)
		Effect.CHANCE_BAR:
			return "每小节 %d%% 机率：这一小节 ×%s" % [roundi(chance * 100.0), _num(amount)]
		Effect.NEXT_BAR:
			return "放完后的下一小节 ×%s" % _num(amount)
		Effect.SECTION_START:
			return "从段落第一小节开始放：+%s" % _num(amount)
	return ""


## 一小节放 Loop 的第几小节（bar 是轨道上的第几小节，0 起）。
func audio_bar(bar: int, start: int) -> int:
	return bar - start if oneshot else bar


static func _num(x: float) -> String:
	return str(snappedf(x, 0.01)).trim_suffix(".0")
