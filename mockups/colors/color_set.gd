class_name MockColorSet
extends Resource
## 色彩 mockup 的一套“色彩”（Ctrl+D 里“色彩是什么”的一档）：音乐定成 Synthwave 以后，原来的“风格”这条轴换成什么。
## 一套四种（names、colors、moods、sounds 一一对应）；names 空着就是“不分色彩”（只看音部）。
## 每种色彩的第几个在四套里意思一样：0 亮、往前冲，1 暗、重，2 梦幻、宽，3 松、软
## （所以同一张 Clip 在每一套里拿到的都是同一个位置，见 color_studio.gd 的 CLIP_SWATCH）。

## Ctrl+D 按钮上的名字。
@export var title: String
## 图例那一栏没有色彩时写的一句（不分色彩时用）。
@export var none_note: String
@export var names: PackedStringArray
@export var colors: PackedColorArray
## 图例里名字下面的一行（短）；空的不显示。
@export var moods: PackedStringArray
## tooltip 里的一句：这种色彩的 Clip 听起来怎样（不分声音的写这一套怎么用）。
@export var sounds: PackedStringArray


func has_colors() -> bool:
	return not names.is_empty()


func count() -> int:
	return names.size()
