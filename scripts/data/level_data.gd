class_name LevelData
extends Resource
## 一场演出（关卡）：给一个 Tracklist（几轨 × 几小节、分几段、哪段有要求）和目标分。一场一个 .tres，在 data/levels/。

@export var id: StringName
## “第 1 场”
@export var title: String
## 场地（“地下室”）
@export var venue: String
@export var bpm: int = 140
@export var key_name: String = "A 小调"
@export var bars: int = 16
@export var tracks: int = 5
## 目标分：演出结束时总分到了就算过关。
@export var target: int = 100
## 段落（按 start 排好，连起来盖满全部小节）。
@export var sections: Array[SectionData] = []


## 这一小节在哪一段（不在任何段里返回 null）。
func section_at(bar: int) -> SectionData:
	for s: SectionData in sections:
		if s.has_bar(bar):
			return s
	return null


## 一小节几秒。
func bar_seconds() -> float:
	return 240.0 / float(bpm)
