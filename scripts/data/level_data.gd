class_name LevelData
extends Resource
## 一场演出（关卡）：给一个 Tracklist（几轨 × 几段，一段 4 小节；每段是前奏、铺垫……哪段有要求）和目标分（通关线）。
## 一场一个 .tres，在 data/levels/。Tracklist 的一格 = 一轨里的一段，正好放一个 Clip（Clip 一律 4 小节，ClipData.BARS）。

@export var id: StringName
## “第 1 场”
@export var title: String
## 场地（“地下室”）
@export var venue: String
## 整个游戏的速度（音乐定成 Synthwave，2026-12-02）。Clip 的声音（tools/render_clips.py）都按这个速度做，一小节 88200 个采样。
const BPM := 120
@export var bpm: int = BPM
@export var key_name: String = "A 小调"
@export var bars: int = 16
@export var tracks: int = 4
## 目标分（通关线）：演出结束时总分到了才算通关。
@export var target: int = 100
## 段落（按 start 排好，一段 4 小节，连起来盖满全部小节）。
@export var sections: Array[SectionData] = []


## 几段（Tracklist 有几列）。
func slots() -> int:
	return bars / ClipData.BARS


## 第 slot 段（0 起）是哪个段落（没有返回 null）。
func section_of(slot: int) -> SectionData:
	return section_at(slot * ClipData.BARS)


## 这一小节在哪一段（不在任何段里返回 null）。
func section_at(bar: int) -> SectionData:
	for s: SectionData in sections:
		if s.has_bar(bar):
			return s
	return null


## 一小节几秒。
func bar_seconds() -> float:
	return 240.0 / float(bpm)
