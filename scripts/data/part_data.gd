class_name PartData
extends Resource
## 音部（Drum、Bass、Lead……）：一个音部一个 .tres，在 data/parts/。Clip 的 part 写这里的 id。

@export var id: StringName
## 显示的名字（音部一般用英文叫：Drum、Bass……）。
@export var title: String
## 中文名（组合表、tooltip 里跟在英文后面）。
@export var subtitle: String
## Clip 的颜色（唱片箱卡片的色条、轨道上的 Clip、组合表的小标签）。
@export var color: Color = Color.WHITE
## 排序：唱片箱、组合表按它排。
@export var order: int = 0
## 图标：白色、透明底的贴图（只用形状，颜色在用的地方用 modulate 上）。在 ui/icons/parts/，
## 用 tools/make_icon_mask.gd 从单色图标做出来。没有就是 null（卡片上显示音部的头一个字母）。
## 从 Flaticon 来的要署名：记在 CREDITS.md。
@export var icon: Texture2D


## 色条上的大写标签（“DRUM”）。
func tag() -> String:
	return title.to_upper()
