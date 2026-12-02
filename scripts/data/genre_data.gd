class_name GenreData
extends Resource
## 风格（House、Trance、Dubstep……）：一个风格一个 .tres，在 data/genres/。Clip 的 genre 写这里的 id。

@export var id: StringName
## 显示的名字（风格名一般就用英文）。
@export var title: String
## 风格标签的字色。
@export var color: Color = Color.WHITE
@export var order: int = 0
