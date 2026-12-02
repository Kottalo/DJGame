class_name Catalog
extends RefCounted
## 按 id 找音部 / 风格的数据（data/parts/<id>.tres、data/genres/<id>.tres）。
## 不依赖自动加载（Game）：数据类、工具脚本（-s 跑的）、自测都能用。ResourceLoader 有缓存，反复找不会反复读盘。

const PARTS_DIR := "res://data/parts/"
const GENRES_DIR := "res://data/genres/"


static func part(id: StringName) -> PartData:
	var path: String = PARTS_DIR + str(id) + ".tres"
	return load(path) as PartData if id != &"" and ResourceLoader.exists(path) else null


static func genre(id: StringName) -> GenreData:
	var path: String = GENRES_DIR + str(id) + ".tres"
	return load(path) as GenreData if id != &"" and ResourceLoader.exists(path) else null


static func part_title(id: StringName) -> String:
	var p: PartData = part(id)
	return p.title if p else str(id)


static func genre_title(id: StringName) -> String:
	var g: GenreData = genre(id)
	return g.title if g else str(id)
