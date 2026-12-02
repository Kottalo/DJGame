extends "res://mockups/neon_studio.gd"
## 色彩 mockup（F6 打开，还没接进游戏）：音乐定成 Synthwave 一种曲风以后，Clip 原来的“风格”（House、Trance……）这条轴
## 换成“色彩”，这里试几种做法。从霓虹 mockup（neon_studio.tscn）继承：同样的顶栏、Tracklist、Clip 栏；
## Technic 那一排换成色彩的图例（mockups/colors/color_swatch），段得分换成段上的色彩组合（color_combo）。
## - 色彩是什么（Ctrl+D）：mockups/colors/sets/ 里的几套（MockColorSet）：霓虹四色（只是标签）、Synthwave 子风格、夜晚时段、不分色彩。
## - 卡片上怎么显示（Ctrl+D）：名字行 / 色条 / 角标 / 光 / 底色（color_tile.gd）。
## - 段上的色彩组合（Ctrl+D）：同色（至少 3 张、全是一种色彩，原来的“纯正”）/ 四色齐（四种都有）/ 两种都算。凑成了就亮，没有分数。
## - 段的要求：原来“要 Trance · Lead”换成“要 ● <色彩> · Lead”，对上了绿、没对上红（音部照关卡数据，色彩见 NEED_SWATCH）。
## - 点 Tracklist 或 Clip 栏里的卡片：换成下一种色彩（只换那一张），试组合和要求；Ctrl+D 里可以换回原来的。
## - 只有样子、悬停和点卡片换色彩：不能拖、不能演奏。

const COLOR_TILE := preload("res://mockups/colors/color_tile.tscn")
const ColorTile := preload("res://mockups/colors/color_tile.gd")
const COLOR_HEAD := preload("res://mockups/colors/color_section_head.tscn")
const COLOR_COMBO := preload("res://mockups/colors/color_combo.tscn")
const SWATCH := preload("res://mockups/colors/color_swatch.tscn")
const COLOR_PANEL := "res://mockups/colors/color_debug_panel.tscn"
const SETS := [
	preload("res://mockups/colors/sets/a_neon.tres"),
	preload("res://mockups/colors/sets/b_substyle.tres"),
	preload("res://mockups/colors/sets/c_night.tres"),
	preload("res://mockups/colors/sets/d_none.tres"),
]
## 段上的色彩组合算哪几种。
enum Combo { SAME, ALL, BOTH }
## 同色至少要几张（和原来的“纯正”一样）。
const SAME_MIN := 3
## 每张 Clip 一开始是第几种色彩。四套里位置的意思一样：0 亮、往前冲，1 暗、重，2 梦幻、宽，3 松、软
## （B 就是 Outrun / Darksynth / Dreamwave / Chillwave）。
const CLIP_SWATCH := {
	&"four_floor": 0, &"rolling_bass": 0, &"supersaw": 0,
	&"techno_drum": 1, &"wobble": 1, &"riser": 1, &"impact": 1,
	&"halftime": 2, &"sub_bass": 2, &"warm_pad": 2, &"arp16": 2,
	&"amen_break": 3, &"pluck": 3, &"stabs": 3,
}
## 有要求的段要第几种色彩（段的 kind → 序号）。原来是“铺垫要 Trance Lead”“高潮要 DnB Drum”。
const NEED_SWATCH := {&"build": 0, &"drop": 1}

var set_index: int = 0
var show_mode: int = ColorTile.Show.LINE
var combo_mode: int = Combo.BOTH


func _ready() -> void:
	super()
	refresh()


## Ctrl+D 打开的是这个画面自己的面板。
func debug_panel_scene() -> PackedScene:
	return load(COLOR_PANEL)


func current_set() -> MockColorSet:
	return SETS[set_index] as MockColorSet


# ---------- 搭画面（换掉霓虹 mockup 的几样） ----------

func _build_board() -> void:
	for track: int in level.tracks:
		var head: Node = TRACK.instantiate()
		%TrackList.add_child(head)
		head.show_track(track)
	for slot: int in level.slots():
		%Heads.add_child(COLOR_HEAD.instantiate())
		%Scores.add_child(COLOR_COMBO.instantiate())
	for track: int in level.tracks:
		for slot: int in level.slots():
			var p: Placement = arrangement.at(track, slot)
			if p:
				_add_tile(%Grid, p.clip)
			else:
				%Grid.add_child(SLOT.instantiate())


func _build_clips() -> void:
	for clip: ClipData in Game.crate:
		var tile: ColorTile = _add_tile(%ClipRow, clip)
		tile.size_flags_horizontal = Control.SIZE_FILL
		tile.size_flags_vertical = Control.SIZE_SHRINK_BEGIN


func _add_tile(parent: Node, clip: ClipData) -> ColorTile:
	var tile: ColorTile = COLOR_TILE.instantiate()
	parent.add_child(tile)
	tile.show_clip(clip, look)
	tile.set_color(current_set(), int(CLIP_SWATCH.get(clip.id, 0)), show_mode, look)
	tile.recolored.connect(refresh)
	return tile


## Technic 那一排：换成色彩的图例。
func _build_technics() -> void:
	_build_legend()


func _build_legend() -> void:
	for old: Node in %Technics.get_children():
		%Technics.remove_child(old)
		old.queue_free()
	var colors: MockColorSet = current_set()
	if not colors.has_colors():
		var note: Control = SWATCH.instantiate()
		%Technics.add_child(note)
		note.show_note(colors.title, colors.none_note)
		return
	for i: int in colors.count():
		var swatch: Control = SWATCH.instantiate()
		%Technics.add_child(swatch)
		swatch.show_swatch(colors.names[i], colors.moods[i], colors.sounds[i], colors.colors[i])


# ---------- 旋钮（Ctrl+D） ----------

func set_identity(index: int) -> void:
	set_index = index
	for tile: ColorTile in color_tiles():
		tile.set_color(current_set(), tile.swatch, show_mode, look)
	_build_legend()
	refresh()


func set_show(mode: int) -> void:
	show_mode = mode
	for tile: ColorTile in color_tiles():
		tile.set_color(current_set(), tile.swatch, mode, look)
	refresh()


func set_combo(mode: int) -> void:
	combo_mode = mode
	refresh()


## 点过的卡片都换回原来的色彩。
func reset_colors() -> void:
	for tile: ColorTile in color_tiles():
		tile.set_color(current_set(), int(CLIP_SWATCH.get(tile.clip.id, 0)), show_mode, look)
	refresh()


## 截图、自测用：铺垫那一段四张换成四种色彩（四色齐），尾声那一段三张换成同一种（同色），高潮的鼓换成要求的色彩。
func demo_combos() -> void:
	# 第 3 轨是 Lead：转一下，让它拿到铺垫要的那一种（0）
	var build: Array[ColorTile] = column_tiles(1)
	for i: int in build.size():
		build[i].set_color(current_set(), (i + 2) % 4, show_mode, look)
	for tile: ColorTile in column_tiles(3):
		tile.set_color(current_set(), 2, show_mode, look)
	for tile: ColorTile in column_tiles(2):
		if tile.clip.part == level.section_of(2).need_part:
			tile.set_color(current_set(), int(NEED_SWATCH.get(StringName(level.section_of(2).kind), 0)), show_mode, look)
	refresh()


## 段头的要求、段下面的组合，按现在每张卡片的色彩重新算。
func refresh() -> void:
	var colors: MockColorSet = current_set()
	var on: bool = colors.has_colors()
	var heads: Array[Node] = %Heads.get_children()
	var combos: Array[Node] = %Scores.get_children()
	for slot: int in level.slots():
		var tiles: Array[ColorTile] = column_tiles(slot)
		var seen: Dictionary = {}
		for tile: ColorTile in tiles:
			seen[tile.swatch] = true
		var same: bool = tiles.size() >= SAME_MIN and seen.size() == 1
		var same_color: Color = colors.colors[tiles[0].swatch] if same and on else Color.WHITE
		var all: bool = on and seen.size() >= colors.count()
		combos[slot].show_combo(on, combo_mode != Combo.ALL, combo_mode != Combo.SAME, same and on, same_color, all)
		var section: SectionData = level.section_of(slot)
		var need: int = int(NEED_SWATCH.get(StringName(section.kind), -1)) if section.has_need() else -1
		var part: PartData = Catalog.part(section.need_part) if section.has_need() else null
		var met: bool = false
		for tile: ColorTile in tiles:
			met = met or (tile.clip.part == section.need_part and (not on or tile.swatch == need))
		heads[slot].show_section(section.title(), part.title if part else "",
			colors.names[need] if on and need >= 0 else "", colors.colors[need] if on and need >= 0 else Color.WHITE, met)


# ---------- 自测用 ----------

## 所有色彩卡片（Tracklist 和 Clip 栏）。
func color_tiles() -> Array[ColorTile]:
	var out: Array[ColorTile] = []
	for node: Node in get_tree().get_nodes_in_group(&"neon_tile"):
		out.append(node as ColorTile)
	return out


## Tracklist 第 slot 段里的卡片（空格不算）。
func column_tiles(slot: int) -> Array[ColorTile]:
	var out: Array[ColorTile] = []
	for track: int in level.tracks:
		var tile: ColorTile = %Grid.get_child(track * level.slots() + slot) as ColorTile
		if tile:
			out.append(tile)
	return out
