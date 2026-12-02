class_name SectionData
extends Resource
## 关卡里的一段（前奏、铺垫、高潮……），4 小节，Tracklist 的一列。放在 LevelData.sections 里（关卡 .tres 的子资源）。
## 有要求的段落：这一段里只要有一个 Clip 合要求（音部对；写了风格的话风格也要对），就算达成。

const TITLES := {&"intro": "前奏", &"build": "铺垫", &"drop": "高潮", &"break": "间奏", &"outro": "尾声"}
const TAGS := {&"intro": "INTRO", &"build": "BUILD-UP", &"drop": "DROP", &"break": "BREAK", &"outro": "OUTRO"}

@export_enum("intro", "build", "drop", "break", "outro") var kind: String = "intro"
## 从第几小节起（0 起）。
@export var start: int = 0
@export var bars: int = 4

@export_group("要求")
## 要哪个音部（空 = 这一段没有要求）。
@export var need_part: StringName
## 要哪个风格（空 = 什么风格都行）。
@export var need_genre: StringName
## 达成：这一段的小节分加起来，再 +百分之几。
@export var bonus: int = 50
## 没达成：这一段的小节分加起来，再 −百分之几。
@export var penalty: int = 50


func has_need() -> bool:
	return need_part != &""


## 段落后面那一小节（不含）。
func end() -> int:
	return start + bars


## 第几段（Tracklist 的第几列，0 起）。
func slot() -> int:
	return start / ClipData.BARS


func has_bar(bar: int) -> bool:
	return bar >= start and bar < end()


func title() -> String:
	return title_of(StringName(kind))


func tag() -> String:
	return TAGS.get(StringName(kind), kind.to_upper())


## 这个 Clip 合不合这一段的要求。
func accepts(clip: ClipData) -> bool:
	return has_need() and clip.part == need_part and (need_genre == &"" or clip.genre == need_genre)


## 要求写成一句（“Trance · Lead”）。
func need_text() -> String:
	if not has_need():
		return ""
	var part_name: String = Catalog.part_title(need_part)
	return part_name if need_genre == &"" else "%s · %s" % [Catalog.genre_title(need_genre), part_name]


static func title_of(kind_id: StringName) -> String:
	return TITLES.get(kind_id, str(kind_id))
