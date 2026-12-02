extends Control
## 霓虹 UI 的 mockup（F6 打开，还没接进游戏）：照 docs/ui/concept_neon_03.png，用 Godot 的 StyleBox 搭出来，
## 以后改细节改参数就行，不用再出图。节点在 neon_studio.tscn，小场景在 mockups/neon/。
## - 样子都是 NeonStyleBox（mockups/neon/neon_style_box.gd：脚本画的 StyleBox，渐变底色、渐变描边、柔和的光），
##   放在主题 neon_theme.tres 里；背景是一个 shader（neon_bg.tres）。
## - 摆的是第 1 场、开局的 Clip、好的示例编排（Demos.GOOD）；每段下面的“段得分”是 Scorer 算的。
## - 上面一排 Technic（以前叫遗物 / Relic）：还没有 Technic 的数据，先拿三条现有的规则当示例，后两格空着。
##   每张是一张唱片 + 写名字的长条（固定圆角，不跟“面板的角”）；效果在 tooltip 里（贴在牌下面，放不下换方向）。
## - 下面一排是 Clip（以前叫唱片箱 / Crate）：开局的 Clip，横着滚。
## - 只有样子和悬停：不能拖、不能演奏（按 LIVE! 不会开始）。
## - Ctrl+D：发光、Clip 卡片（渐变 / 平涂 / 深色）、面板的角、背景几个旋钮（NeonLook）。Clip 卡片固定是圆角（用户定的）。
## 细节在哪里改：形状、边框、光、字号 → mockups/neon/neon_theme.tres；背景的颜色、光晕、网格 → neon_bg.tres；
## 卡片的颜色怎么从音部颜色算 → neon_look.gd / neon_look.tres。

const TILE := preload("res://mockups/neon/neon_tile.tscn")
const SLOT := preload("res://mockups/neon/neon_slot.tscn")
const HEAD := preload("res://mockups/neon/neon_section_head.tscn")
const TRACK := preload("res://mockups/neon/neon_track.tscn")
const SEG := preload("res://mockups/neon/neon_seg_score.tscn")
const TECHNIC := preload("res://mockups/neon/neon_technic.tscn")
const LOOK := preload("res://mockups/neon/neon_look.tres")
const PANEL := "res://mockups/neon/neon_debug_panel.tscn"
## 示例 Technic：先拿这几条规则来摆样子。
const SAMPLE_TECHNICS: Array[StringName] = [&"lock_in", &"detonate", &"flow"]
## 示例 Technic 唱片上的图（卡牌那种图片，潮流漫画风、粗轮廓线，SpriteCook 出方形、shader 裁成圆铺满唱片）。没有的还是圆标 + 字。
const SAMPLE_ART := {&"detonate": preload("res://ui/technic_art/detonate.png")}
const TECHNIC_SLOTS := 5
## 有角的面板（[名字, 类型]）：“面板的角”旋钮换它们的角（切角 / 圆角 / 直角）。
## 圆的、胶囊形的（图标、分数章、分数条、要求标签）和 Clip 卡片不在这里。
const CORNERED := [
	[&"panel", &"NeonGlass"], [&"panel", &"NeonBoard"], [&"panel", &"NeonTray"], [&"panel", &"TitlePlate"],
	[&"normal", &"LiveButton"], [&"hover", &"LiveButton"], [&"pressed", &"LiveButton"],
	[&"panel", &"SectionHead"], [&"panel", &"TechnicTab"], [&"panel", &"ClipTab"],
]
## 背景的旋钮动的几个参数。
const BG_PARAMS: Array[StringName] = [&"haze_strength", &"grid_strength", &"horizon_glow"]

var look: NeonLook
var level: LevelData
var arrangement: Arrangement
var result: Scorer.Result


func _ready() -> void:
	look = LOOK.duplicate() as NeonLook
	level = Game.level
	(%Title as Label).text = "%s · %s" % [level.title, level.venue]
	(%Target as Label).text = str(level.target)
	var mark: Control = %Mark
	mark.anchor_left = ScoreMeter.NOTCH_AT
	mark.anchor_right = ScoreMeter.NOTCH_AT
	arrangement = Arrangement.new(level)
	Demos.place(arrangement, Game.crate, Demos.GOOD)
	result = Scorer.evaluate(level, arrangement.placements, Game.rulebook(), 1, false)
	_build_board()
	_build_clips()
	_build_technics()
	set_score(0)
	apply_look()


## Ctrl+D 打开的是这个画面自己的面板（debug/debug_overlay.gd 认这个方法）。
func debug_panel_scene() -> PackedScene:
	return load(PANEL)


# ---------- 搭画面 ----------

func _build_board() -> void:
	for track: int in level.tracks:
		var head: Node = TRACK.instantiate()
		%TrackList.add_child(head)
		head.show_track(track)
	for slot: int in level.slots():
		var section_head: Node = HEAD.instantiate()
		%Heads.add_child(section_head)
		section_head.show_section(level.section_of(slot))
		var seg: Node = SEG.instantiate()
		%Scores.add_child(seg)
		seg.show_score(result.segments[slot].total)
	for track: int in level.tracks:
		for slot: int in level.slots():
			var p: Placement = arrangement.at(track, slot)
			if p:
				var tile: NeonTile = TILE.instantiate()
				%Grid.add_child(tile)
				tile.show_clip(p.clip, look)
			else:
				%Grid.add_child(SLOT.instantiate())


func _build_clips() -> void:
	for clip: ClipData in Game.crate:
		var tile: NeonTile = TILE.instantiate()
		tile.size_flags_horizontal = Control.SIZE_FILL
		tile.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		%ClipRow.add_child(tile)
		tile.show_clip(clip, look)


func _build_technics() -> void:
	for i: int in TECHNIC_SLOTS:
		if i >= SAMPLE_TECHNICS.size():
			var slot: NeonSlot = SLOT.instantiate()
			slot.record = true
			%Technics.add_child(slot)
			continue
		var rule: RuleData = _rule(SAMPLE_TECHNICS[i])
		var card: Node = TECHNIC.instantiate()
		%Technics.add_child(card)
		card.show_technic(rule.title, rule.describe(Game.drum_by), RuleData.points_text(rule.points),
			look.accents[i % look.accents.size()])
		if SAMPLE_ART.has(rule.id):
			card.set_art(SAMPLE_ART[rule.id])


func _rule(id: StringName) -> RuleData:
	for r: RuleData in Game.rules:
		if r.id == id:
			return r
	return null


## 分数条：数字、填到哪（通关线在 ScoreMeter.NOTCH_AT 那里，和编排画面一样）。
func set_score(points: int) -> void:
	(%Score as Label).text = str(points)
	var fill: Control = %Fill
	fill.anchor_right = clampf(points / (level.target / ScoreMeter.NOTCH_AT), 0.0, 1.0)
	fill.visible = points > 0


# ---------- 旋钮（NeonLook） ----------

func set_glow(value: float) -> void:
	look.glow = value
	apply_look()


func set_tile(value: NeonLook.Tile) -> void:
	look.tile = value
	apply_look()


func set_corner(value: NeonLook.PanelCorner) -> void:
	look.corner = value
	apply_look()


func set_backdrop(value: NeonLook.Backdrop) -> void:
	look.backdrop = value
	apply_look()


## 主题里所有的 NeonStyleBox（一个只出现一次）。
func neon_boxes() -> Array[NeonStyleBox]:
	var out: Array[NeonStyleBox] = []
	for type_name: String in theme.get_stylebox_type_list():
		for item: String in theme.get_stylebox_list(type_name):
			var box: NeonStyleBox = theme.get_stylebox(item, type_name) as NeonStyleBox
			if box and not out.has(box):
				out.append(box)
	return out


## 按 look 把主题里的 StyleBox、卡片、虚线框、背景都调一遍。主题和背景材质是共用的资源：
## 第一次动之前把原来的值记在它们的 meta 里，之后都从原来的值算（重开画面也一样）。
func apply_look() -> void:
	for box: NeonStyleBox in neon_boxes():
		box.glow_strength = _base(box, &"glow", box.glow_strength) * look.glow
	for pair: Array in CORNERED:
		var box: NeonStyleBox = theme.get_stylebox(pair[0], pair[1]) as NeonStyleBox
		var radii: Array = _base(box, &"radii", [box.corner_radius_top_left, box.corner_radius_top_right,
			box.corner_radius_bottom_right, box.corner_radius_bottom_left])
		var square: bool = look.corner == NeonLook.PanelCorner.SQUARE
		box.corner_radius_top_left = 0 if square else radii[0]
		box.corner_radius_top_right = 0 if square else radii[1]
		box.corner_radius_bottom_right = 0 if square else radii[2]
		box.corner_radius_bottom_left = 0 if square else radii[3]
		box.corner_style = NeonStyleBox.CornerStyle.ROUND if look.corner == NeonLook.PanelCorner.ROUND else NeonStyleBox.CornerStyle.CHAMFER
	# 卡片上好色的 StyleBox 是从主题里的复制出来的：主题动过了，都重做
	look.forget()
	for tile: Node in get_tree().get_nodes_in_group(&"neon_tile"):
		(tile as NeonTile).apply_look(look)
	for slot: Node in get_tree().get_nodes_in_group(&"neon_slot"):
		(slot as NeonSlot).set_corner(look.corner)
	var bg: ShaderMaterial = (%Bg as CanvasItem).material as ShaderMaterial
	for param: StringName in BG_PARAMS:
		var base: float = _base(bg, param, bg.get_shader_parameter(param))
		var on: bool = look.backdrop == NeonLook.Backdrop.GRID or (param == &"haze_strength" and look.backdrop == NeonLook.Backdrop.HAZE)
		bg.set_shader_parameter(param, base if on else 0.0)


## 资源上记的原来的值（没记过就记下 value）。
func _base(res: Resource, key: StringName, value: Variant) -> Variant:
	var meta: StringName = StringName("neon_base_" + key)
	if not res.has_meta(meta):
		res.set_meta(meta, value)
	return res.get_meta(meta)


# ---------- 自测用 ----------

func grid_tiles() -> Array[Control]:
	var out: Array[Control] = []
	for c: Node in %Grid.get_children():
		out.append(c as Control)
	return out


func clip_tiles() -> Array[NeonTile]:
	var out: Array[NeonTile] = []
	for c: Node in %ClipRow.get_children():
		out.append(c as NeonTile)
	return out
