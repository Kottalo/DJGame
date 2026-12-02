extends Control
## 编排画面（现在唯一的画面，F5 就是它；是第一个能玩的 mockup）。
## 上面是 Tracklist（几轨 × 几小节，分成几段，有的段有要求），下面是唱片箱和组合表。
## - 编排：把唱片箱的 Clip 拖到轨道上（Clip 的左边吸到小节线上），轨道上的拖着挪，右键或拖回唱片箱拿掉；点卡片试听。
## - 演奏（▶ 或空格）：按编排拼出声音放出来。一小节放完结算一小节：每个 Clip 的分从它身上飘起来、凑成的组合在组合表里亮一下、
##   这一小节的分在下面那一格弹出来、上面的总分滚上去；一段放完结算这一段的要求（达成加分、没达成扣分）；放完出结果。
##   分在按下演奏时就用 Scorer 一次算好（GigClock 节点），画面跟着进度放出来，画面上的分和结算一定对得上。
## - 还没定的规则在 Ctrl+D 调试面板里切（Game.one_use、Game.preview_combos、目标分、演奏速度），
##   还有“摆一套示例编排”（demo）、“清空轨道”（clear_tracks）。
## 节点在 studio.tscn；一格一格的东西（轨道头、段落、每小节的格子、卡片、组合）是 screens/kit/ 的小场景，这里按数据摆。

enum Mode { EDIT, PLAY, RESULT }

## 调试面板的“摆一套示例编排”：[Clip id, 第几轨, 从第几小节起]（都从 0 数）。平均 366 分（tools/level_sim.gd 那样算）。
const DEMO := [
	[&"four_floor", 0, 0], [&"halftime", 0, 4], [&"amen_break", 0, 8],
	[&"wobble", 1, 2], [&"sub_bass", 1, 4], [&"rolling_bass", 1, 12],
	[&"supersaw", 2, 6], [&"pluck", 2, 10],
	[&"warm_pad", 3, 0], [&"stabs", 3, 8],
	[&"riser", 4, 6], [&"impact", 4, 8], [&"vocal_chop", 4, 11], [&"arp16", 4, 12],
]
## 每个 Clip 的分从哪里飘起来：那一小节、那一轨的上边往下一点。
const CLIP_PLATE_Y := 8.0
## 放完到出结果停多久（让最后的分滚完）。
const RESULT_DELAY := 0.7

@export var card_scene: PackedScene
@export var track_head_scene: PackedScene
@export var section_head_scene: PackedScene
@export var bar_cell_scene: PackedScene
@export var combo_row_scene: PackedScene
@export var plate_scene: PackedScene

@onready var _grid: StudioGrid = %Grid
@onready var _ruler: Control = %Ruler
@onready var _playhead: Control = %Playhead
@onready var _cards_box: GridContainer = %Cards
@onready var _crate: PanelContainer = %Crate
@onready var _crate_count: Label = %CrateCount
@onready var _combo_list: VBoxContainer = %ComboList
@onready var _track_heads: VBoxContainer = %TrackHeads
@onready var _section_row: Control = %SectionRow
@onready var _cells_box: HBoxContainer = %Cells
@onready var _play: Button = %Play
@onready var _bar_now: Label = %BarNow
@onready var _score: Label = %Score
@onready var _meter: ProgressBar = %Meter
@onready var _target: Label = %Target
@onready var _verdict: Label = %Verdict
@onready var _float_layer: Control = %FloatLayer
@onready var _toast: FloatPlate = %Toast
@onready var _result: ResultPanel = %Result
@onready var _fade: ColorRect = %Fade
@onready var _preview: AudioStreamPlayer = %Preview
@onready var _perf: GigClock = %GigClock

var level: LevelData
var arrangement: Arrangement
var mode: Mode = Mode.EDIT
## 唱片箱（这一局的，Game.crate；同一种 Clip 可以有几张）。
var crate: Array[ClipData] = []
## 上一次演奏的结算（自测用）。
var last_result: Scorer.Result
## 演奏时画面上的总分：放完的小节的分 + 已经结束的段落加减的分。放完时等于 last_result.total。
var banked: int = 0

var _cards: Array[ClipCard] = []
var _heads: Array[TrackHead] = []
var _sections: Array[SectionHead] = []
var _cells: Array[BarCell] = []
var _rows: Dictionary = {}   # 组合 id → ComboRow
var _shown: float = 0.0
var _roll: Tween
var _meter_tween: Tween
var _listening: ClipCard = null


func _ready() -> void:
	level = Game.level
	crate = Game.crate
	arrangement = Arrangement.new(level)
	_build()
	arrangement.changed.connect(_on_arrangement_changed)
	_grid.card_free = _card_free
	_grid.setup(arrangement)
	_grid.card_dropped.connect(_on_card_dropped)
	_grid.block_moved.connect(_on_block_moved)
	_grid.drop_denied.connect(_on_drop_denied)
	_grid.remove_requested.connect(_on_remove_requested)
	_crate.block_returned.connect(_on_remove_requested)
	_play.pressed.connect(toggle_play)
	_perf.beat.connect(_on_beat)
	_perf.bar_done.connect(_on_bar_done)
	_perf.section_done.connect(_on_section_done)
	_perf.finished.connect(_on_finished)
	_result.back_requested.connect(back_to_edit)
	_result.fresh_requested.connect(_fresh)
	_preview.finished.connect(_stop_listening)
	Game.options_changed.connect(_on_options_changed)
	_show_idle()
	_on_arrangement_changed()
	Fx.fade_in(_fade)


## 按这一场的数据摆出轨道头、段落、每小节的格子、唱片箱的卡片、组合表。
func _build() -> void:
	(%LevelTitle as Label).text = "%s · %s" % [level.title, level.venue]
	(%LevelSub as Label).text = "%d BPM · %s · %d 小节 · %d 轨" % [level.bpm, level.key_name, level.bars, level.tracks]
	for i: int in level.tracks:
		var head: TrackHead = track_head_scene.instantiate()
		_track_heads.add_child(head)
		head.show_track(i)
		_heads.append(head)
	var row_h: float = _section_row.custom_minimum_size.y
	for s: SectionData in level.sections:
		var head: SectionHead = section_head_scene.instantiate()
		_section_row.add_child(head)
		head.show_section(s)
		head.position = Vector2(s.start * StudioGrid.BAR_W + StudioGrid.PAD.x, 0.0)
		head.size = Vector2(s.bars * StudioGrid.BAR_W - StudioGrid.PAD.x * 2.0, row_h)
		_sections.append(head)
	for b: int in level.bars:
		var cell: BarCell = bar_cell_scene.instantiate()
		_cells_box.add_child(cell)
		_cells.append(cell)
	_ruler.level = level
	for i: int in crate.size():
		var card: ClipCard = card_scene.instantiate()
		_cards_box.add_child(card)
		card.show_clip(crate[i], i)
		card.listen_requested.connect(_listen)
		card.drag_refused.connect(_on_drag_refused)
		_cards.append(card)
	for c: ComboData in Game.combos:
		var row: ComboRow = combo_row_scene.instantiate()
		_combo_list.add_child(row)
		row.show_combo(c)
		_rows[c.id] = row


# ---------- 编排 ----------

func _card_free(card: int) -> bool:
	return not Game.one_use or arrangement.card_uses(card) == 0


func _on_card_dropped(card: int, track: int, start: int) -> void:
	if mode != Mode.EDIT:
		return
	if arrangement.place(crate[card], track, start, card) == null:
		_on_drop_denied()
		return
	_stop_listening()
	Game.sfx("place")


func _on_block_moved(p: Placement, track: int, start: int) -> void:
	if mode != Mode.EDIT:
		return
	if p.track == track and p.start == start:
		return
	if not arrangement.move(p, track, start):
		_on_drop_denied()
		return
	Game.sfx("place", -2.0, 1.08)


func _on_drop_denied() -> void:
	Game.sfx("deny")
	toast("这里放不下：和同一轨的 Clip 重叠了")


func _on_remove_requested(p: Placement) -> void:
	if mode != Mode.EDIT or not arrangement.placements.has(p):
		return
	arrangement.remove(p)
	Game.sfx("remove")


func _on_drag_refused(_card: ClipCard) -> void:
	Game.sfx("deny")
	toast("这张已经放上轨道了：一场只能放一次")


## 编排变了：段落的要求、卡片的“已放上”、轨道头写的、唱片箱的计数、组合预览跟着变。
func _on_arrangement_changed() -> void:
	for head: SectionHead in _sections:
		head.set_met(arrangement.section_met(head.section))
	var placed: int = 0
	for card: ClipCard in _cards:
		var uses: int = arrangement.card_uses(card.index)
		card.set_used(Game.one_use and uses > 0)
		if uses > 0:
			placed += 1
	if Game.one_use:
		_crate_count.text = "已放上 %d / %d" % [placed, _cards.size()]
	else:
		_crate_count.text = "轨道上 %d 个 Clip" % arrangement.placements.size()
	for i: int in _heads.size():
		_heads[i].show_summary(_track_summary(i))
	_show_previews()


func _track_summary(track: int) -> String:
	var n: int = 0
	for p: Placement in arrangement.placements:
		if p.track == track:
			n += 1
	return "%d 个 Clip" % n if n > 0 else "空"


## 编排时每小节下面的格子：开了“编排时显示组合”就写着这一小节会凑成什么组合，没开就空着。
func _show_previews() -> void:
	if mode != Mode.EDIT:
		return
	for b: int in _cells.size():
		if Game.preview_combos:
			var found: Array[ComboData] = Scorer.combos_at(arrangement.playing_at(b), Game.combos)
			_cells[b].preview(found[0], found[1])
		else:
			_cells[b].clear()


func _on_options_changed() -> void:
	_perf.set_speed(Game.speed)
	_preview.pitch_scale = 1.0
	if Game.one_use and _drop_repeats() > 0:
		toast("一场只能放一次：同一张多放的拿掉了")
	_show_target()
	_on_arrangement_changed()


## 改回“一场只能放一次”时，同一张卡放了几次的只留第一个。返回拿掉了几个。
func _drop_repeats() -> int:
	var seen: Dictionary = {}
	var extra: Array[Placement] = []
	for p: Placement in arrangement.placements:
		if seen.has(p.card):
			extra.append(p)
		seen[p.card] = true
	for p: Placement in extra:
		arrangement.remove(p)
	return extra.size()


# ---------- 试听 ----------

func _listen(card: ClipCard) -> void:
	if mode != Mode.EDIT:
		return
	if _listening == card:
		_stop_listening()
		return
	_stop_listening()
	_listening = card
	card.set_listening(true)
	_preview.stream = card.clip.audio
	_preview.play()


func _stop_listening() -> void:
	if _listening:
		_listening.set_listening(false)
		_listening = null
	_preview.stop()


func listening() -> ClipCard:
	return _listening


# ---------- 演奏 ----------

func toggle_play() -> void:
	if mode == Mode.EDIT:
		play()
	elif mode == Mode.PLAY:
		back_to_edit()


func play() -> void:
	if mode != Mode.EDIT:
		return
	if arrangement.is_empty():
		Game.sfx("deny")
		Fx.shake(_play)
		toast("先从唱片箱把 Clip 拖到轨道上")
		return
	_stop_listening()
	mode = Mode.PLAY
	_perf.start(level, arrangement.placements, Game.combos, randi())
	last_result = _perf.result
	banked = 0
	_shown = 0.0
	_score.text = "0"
	_meter.value = 0.0
	_meter.theme_type_variation = &""
	_grid.locked = true
	for card: ClipCard in _cards:
		card.locked = true
	for cell: BarCell in _cells:
		cell.clear()
	for head: SectionHead in _sections:
		head.reset(arrangement.section_met(head.section))
	_play.text = "■  停止"
	_play.theme_type_variation = &"StopButton"
	_playhead.visible = true
	_update_playhead()
	_show_verdict()


## 回到编排（演奏到一半按停止、结果面板的“回去改编排”）。编排留着。
func back_to_edit() -> void:
	if _perf.running:
		_perf.stop()
	_perf.player.stop()
	mode = Mode.EDIT
	_result.close()
	_grid.locked = false
	_grid.now_bar = -1
	for card: ClipCard in _cards:
		card.locked = false
	for head: TrackHead in _heads:
		head.reset()
	for head: SectionHead in _sections:
		head.reset(arrangement.section_met(head.section))
	_play.text = "▶  演奏"
	_play.theme_type_variation = &"PlayButton"
	_show_idle()
	_on_arrangement_changed()


func _fresh() -> void:
	back_to_edit()
	arrangement.clear()


func _process(_delta: float) -> void:
	if mode == Mode.PLAY:
		_update_playhead()


func _update_playhead() -> void:
	var x: float = clampf(_perf.bar_position() * StudioGrid.BAR_W, 0.0, _grid.size.x)
	_playhead.position.x = x - _playhead.size.x * 0.5
	_ruler.head_x = x


func _on_beat(index: int) -> void:
	var bar: int = index / GigClock.BEATS_PER_BAR
	var downbeat: bool = index % GigClock.BEATS_PER_BAR == 0
	var strength: float = 1.0 if downbeat else 0.45
	_grid.pulse(bar, strength)
	for p: Placement in arrangement.playing_at(bar):
		_heads[p.track].blink(_part_color(p.clip), strength)
	if downbeat:
		_start_bar(bar)


func _start_bar(bar: int) -> void:
	_grid.now_bar = bar
	_ruler.now_bar = bar
	_cells[bar].set_now(true)
	_bar_now.text = "%d / %d" % [bar + 1, level.bars]
	Fx.pop(_bar_now, 1.15, 0.2)
	for i: int in _heads.size():
		var p: Placement = arrangement.at(i, bar)
		_heads[i].show_summary(p.clip.title if p else "—")


func _on_bar_done(r: Scorer.BarResult) -> void:
	var cell: BarCell = _cells[r.bar]
	cell.settle(r)
	var origin: Vector2 = _float_layer.get_global_transform_with_canvas().affine_inverse() * _grid.get_global_transform_with_canvas().origin
	for cs: Scorer.ClipScore in r.clips:
		var at := Vector2((r.bar + 0.5) * StudioGrid.BAR_W, cs.placement.track * StudioGrid.TRACK_H + CLIP_PLATE_Y)
		_plate("+%d" % cs.value, origin + at, FloatPlate.Look.SCORE, 22.0)
	var top := Vector2((r.bar + 0.5) * StudioGrid.BAR_W, 0.0)
	for i: int in r.notes.size():
		_plate(r.notes[i], origin + top - Vector2(0.0, 30.0 * i), FloatPlate.Look.NOTE, 18.0, true)
	if r.combo and _rows.has(r.combo.id):
		_rows[r.combo.id].flash()
	if r.genre_combo and _rows.has(r.genre_combo.id):
		_rows[r.genre_combo.id].flash()
	Game.sfx("tick", -3.0, 1.0 + clampf(r.score / 120.0, 0.0, 0.6))
	if r.combo or r.genre_combo:
		Game.sfx("combo", -5.0)
	_bank(r.score)


func _on_section_done(s: Scorer.SectionResult) -> void:
	var head: SectionHead = _sections[level.sections.find(s.section)]
	if not s.section.has_need():
		return
	head.settle(s.met)
	var rect: Rect2 = head.get_global_rect()
	var at: Vector2 = _float_layer.get_global_transform_with_canvas().affine_inverse() * Vector2(rect.get_center().x, rect.position.y + 10.0)
	if s.met:
		_plate("达成 %s" % ResultPanel.signed(s.delta), at, FloatPlate.Look.GOOD, 30.0)
		Game.sfx("section_ok", -2.0)
	else:
		_plate("没达成 %s" % ResultPanel.signed(s.delta), at, FloatPlate.Look.BAD, 30.0)
		Game.sfx("section_fail", -2.0)
	_bank(s.delta)


func _on_finished() -> void:
	_grid.now_bar = -1
	_ruler.now_bar = -1
	_playhead.visible = false
	_ruler.head_x = -1.0
	await get_tree().create_timer(RESULT_DELAY).timeout
	if mode != Mode.PLAY:
		return
	mode = Mode.RESULT
	_result.open(level, last_result)
	Game.sfx("win" if last_result.total >= level.target else "lose")


## 分数加上 n：总分滚过去、目标条涨上去、写还差多少。
func _bank(n: int) -> void:
	var before: int = banked
	banked += n
	if _roll:
		_roll.kill()
	_roll = create_tween()
	_roll.tween_method(_set_score, _shown, float(banked), 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if n != 0:
		Fx.pop(_score, 1.12 if n > 0 else 0.92, 0.22)
	if _meter_tween:
		_meter_tween.kill()
	_meter_tween = create_tween()
	_meter_tween.tween_property(_meter, "value", clampf(float(banked) / maxf(1.0, level.target), 0.0, 1.0), 0.35)
	var full: bool = banked >= level.target
	_meter.theme_type_variation = &"HypeMeterFull" if full else &""
	if full and before < level.target:
		Fx.pop(_meter, 1.06, 0.3)
	_show_verdict()


func _set_score(v: float) -> void:
	_shown = v
	_score.text = "%d" % roundi(v)


func _show_verdict() -> void:
	_verdict.text = "达标！" if banked >= level.target else "还差 %d" % (level.target - banked)


func _show_target() -> void:
	_target.text = "目标 %d" % level.target


func _show_idle() -> void:
	_bar_now.text = "– / %d" % level.bars
	_score.text = "0"
	_shown = 0.0
	banked = 0
	_meter.value = 0.0
	_meter.theme_type_variation = &""
	_verdict.text = ""
	_playhead.visible = false
	_ruler.now_bar = -1
	_ruler.head_x = -1.0
	_show_target()


# ---------- 提示、飘字 ----------

func toast(text: String) -> void:
	var rect: Rect2 = (%TopBar as Control).get_global_rect()
	_toast.toast(text, Vector2(rect.get_center().x, rect.end.y + 14.0))


func _plate(text: String, at: Vector2, look: FloatPlate.Look, rise: float, above: bool = false) -> void:
	var plate: FloatPlate = plate_scene.instantiate()
	_float_layer.add_child(plate)
	plate.pop_up(text, at, look, rise, above)


func _part_color(clip: ClipData) -> Color:
	var part: PartData = Catalog.part(clip.part)
	return part.color if part else Color.WHITE


# ---------- 键盘 ----------

func _unhandled_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key and key.pressed and not key.echo and key.keycode == KEY_SPACE and not key.ctrl_pressed and not key.alt_pressed:
		get_viewport().set_input_as_handled()
		if mode == Mode.RESULT:
			back_to_edit()
		else:
			toggle_play()


# ---------- 调试（Ctrl+D 面板里按的）----------

## 摆一套示例编排（先清空；找唱片箱里还没用的那张）。
func demo() -> void:
	if mode != Mode.EDIT:
		back_to_edit()
	arrangement.clear()
	for row: Array in DEMO:
		for i: int in crate.size():
			if crate[i].id == row[0] and arrangement.card_uses(i) == 0:
				arrangement.place(crate[i], row[1], row[2], i)
				break
	Game.sfx("place")


func clear_tracks() -> void:
	if mode != Mode.EDIT:
		back_to_edit()
	arrangement.clear()
	Game.sfx("remove")


# ---------- 自测用 ----------

func card_at(i: int) -> ClipCard:
	return _cards[i]


func cards() -> Array[ClipCard]:
	return _cards


func cell_at(bar: int) -> BarCell:
	return _cells[bar]


func section_head(i: int) -> SectionHead:
	return _sections[i]


func track_head(i: int) -> TrackHead:
	return _heads[i]


func combo_row(id: StringName) -> ComboRow:
	return _rows.get(id)


func grid_view() -> StudioGrid:
	return _grid


func result_panel() -> ResultPanel:
	return _result


func toast_plate() -> FloatPlate:
	return _toast


func gig_clock() -> GigClock:
	return _perf
