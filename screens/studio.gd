extends Control
## 编排画面（现在唯一的画面，F5 就是它；是能玩的 mockup）。
## 上面是顶栏（演奏、小节数、大号分数条和通关线），中间是 Tracklist（4 轨 × 4 段，一段 4 小节，一格放一个 Clip），
## 下面是唱片箱和规则表（叠 / 接 / 位置三页）。
## - 编排：把唱片箱的 Clip 拖进格子（吸到那一格），拖到有 Clip 的格子上两个互换，右键或拖回唱片箱拿掉；点卡片试听。
## - 演奏（▶ 或空格）：按编排拼出声音放出来，跟着进度结算：
##   · 每小节：每个 Clip 的分从它身上飘起来，金币飞进分数条；
##   · 一段开始：“接”的规则（两段之间那条线亮一下，横幅打出来）；
##   · 一段放完：组合和倍数、“叠”“位置”的规则、段落要求，一条一条打出来（加分绿、扣分红，牵涉到的 Clip 亮一下 / 抖一下），
##     这一段的分很多时画面震一下、闪一下、爆一团粒子；
##   · 分数条过了通关线：线变绿、爆金色的粒子；放完出结果（到了通关线才算通关）。
##   分在按下演奏时就用 Scorer 一次算好（GigClock 节点），画面跟着进度放出来，画面上的分和结算一定对得上。
##   一段放完的那几条按顺序排着放（_enqueue），放完、金币飞完才出结果。
## - 还没定的规则在 Ctrl+D 调试面板里切（Game.one_use、Game.preview、Game.drum_by、Game.penalty_scale、目标分、演奏速度），
##   还有两套示例编排（demo_good、demo_bad）和清空轨道（clear_tracks）。
## 节点在 studio.tscn；一格一格的东西（轨道头、段落、每段的结算格、卡片、组合、规则）是 screens/kit/ 的小场景，这里按数据摆。

enum Mode { EDIT, PLAY, RESULT }

## 每个 Clip 的分从哪里飘起来：那一小节、那一轨的上边往下一点。
const CLIP_PLATE_Y := 10.0
## 放完到出结果停多久。
const RESULT_DELAY := 0.7
## 一段放完时，结算一条一条出来的间隔（秒）。
const STEP := 0.24
## 金币从 Clip 飞到分数条要多久（到了才进分）。
const COIN_TIME := 0.45
## 一段的分到这么多：画面震一下、闪一下、爆粒子。
const BIG_SEGMENT := 150
## 横幅一条一条往下排，隔多少像素。
const BANNER_GAP := 46.0
const BANNER_TOP := 40.0
const GOLD := Color(1.0, 0.8, 0.3)
const RED := Color(1.0, 0.36, 0.4)

@export var card_scene: PackedScene
@export var track_head_scene: PackedScene
@export var section_head_scene: PackedScene
@export var segment_cell_scene: PackedScene
@export var combo_row_scene: PackedScene
@export var rule_row_scene: PackedScene
@export var plate_scene: PackedScene
@export var coin_scene: PackedScene
@export var burst_scene: PackedScene

@onready var _margin: Control = %Margin
@onready var _grid: StudioGrid = %Grid
@onready var _ruler: Control = %Ruler
@onready var _playhead: Control = %Playhead
@onready var _cards_box: GridContainer = %Cards
@onready var _crate: PanelContainer = %Crate
@onready var _crate_count: Label = %CrateCount
@onready var _combo_list: VBoxContainer = %ComboList
## 规则表的三页（叠、接、位置，按 RuleData.Group 的顺序）：放规则的列表、整页、上面的分页按钮。
@onready var _rule_lists: Array = [%StackList, %ChainList, %PlaceList]
@onready var _rule_pages: Array = [%StackPage, %ChainPage, %PlacePage]
@onready var _tabs: Array = [%StackTab, %ChainTab, %PlaceTab]
@onready var _rule_scroll: ScrollContainer = %RuleScroll
@onready var _track_heads: VBoxContainer = %TrackHeads
@onready var _section_row: Control = %SectionRow
@onready var _cells_box: HBoxContainer = %Cells
@onready var _play: Button = %Play
@onready var _bar_now: Label = %BarNow
@onready var _meter: ScoreMeter = %Meter
@onready var _float_layer: Control = %FloatLayer
@onready var _flash: ColorRect = %Flash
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
## 演奏时进了分数条的分。放完时等于 last_result.total。
var banked: int = 0

var _cards: Array[ClipCard] = []
var _heads: Array[TrackHead] = []
var _sections: Array[SectionHead] = []
var _cells: Array[SegmentCell] = []
var _combo_rows: Dictionary = {}   # 组合 id → ComboRow
var _rule_rows: Dictionary = {}   # 规则 id → RuleRow
var _listening: ClipCard = null
## 第几次演奏（停了、重来了就变：还没放完的那些不再放）。
var _play_id: int = 0
## 排着等着放的结算（一段开始、一段放完的那几条）。
var _queue: Array[Callable] = []
var _queue_busy: bool = false
## 还没进分的（金币还在飞）。
var _pending: int = 0
var _flash_tween: Tween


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
	_perf.segment_started.connect(_on_segment_started)
	_perf.segment_done.connect(_on_segment_done)
	_perf.finished.connect(_on_finished)
	_meter.reached.connect(_on_reached)
	_result.back_requested.connect(back_to_edit)
	_result.fresh_requested.connect(_fresh)
	_preview.finished.connect(_stop_listening)
	for i: int in _tabs.size():
		(_tabs[i] as Button).pressed.connect(show_rule_page.bind(i))
	Game.options_changed.connect(_on_options_changed)
	show_rule_page(0)
	_show_idle()
	_on_arrangement_changed()
	Fx.fade_in(_fade)


## 按这一场的数据摆出轨道头、段落、每段的结算格、唱片箱的卡片、组合和规则。
func _build() -> void:
	(%LevelTitle as Label).text = "%s · %s" % [level.title, level.venue]
	(%LevelSub as Label).text = "%d BPM · %s · %d 段 × %d 轨" % [level.bpm, level.key_name, level.slots(), level.tracks]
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
	for slot: int in level.slots():
		var cell: SegmentCell = segment_cell_scene.instantiate()
		_cells_box.add_child(cell)
		cell.clear()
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
		_combo_rows[c.id] = row
	for r: RuleData in Game.rules:
		var row: RuleRow = rule_row_scene.instantiate()
		(_rule_lists[r.group()] as Container).add_child(row)
		row.show_rule(r, Game.drum_by, Game.penalty_scale)
		_rule_rows[r.id] = row


## 规则表翻到第 i 页（0 叠、1 接、2 位置）。
func show_rule_page(i: int) -> void:
	for k: int in _rule_pages.size():
		(_rule_pages[k] as Control).visible = k == i
		(_tabs[k] as Button).set_pressed_no_signal(k == i)
	_rule_scroll.scroll_vertical = 0


# ---------- 编排 ----------

func _card_free(card: int) -> bool:
	return not Game.one_use or arrangement.card_uses(card) == 0


func _on_card_dropped(card: int, track: int, slot: int) -> void:
	if mode != Mode.EDIT:
		return
	if arrangement.place(crate[card], track, slot, card) == null:
		_on_drop_denied(&"taken")
		return
	_stop_listening()
	Game.sfx("place")


func _on_block_moved(p: Placement, track: int, slot: int) -> void:
	if mode != Mode.EDIT or (p.track == track and p.slot == slot):
		return
	var swapped: bool = arrangement.at(track, slot) != null
	if not arrangement.move(p, track, slot):
		_on_drop_denied(&"taken")
		return
	Game.sfx("place", -2.0, 0.92 if swapped else 1.08)


func _on_drop_denied(reason: StringName) -> void:
	Game.sfx("deny")
	if reason == &"used":
		toast("这张已经放上轨道了：一场只能放一次")
	else:
		toast("这一格已经有 Clip 了：先拿掉，或者把轨道上的 Clip 拖过来互换")


func _on_remove_requested(p: Placement) -> void:
	if mode != Mode.EDIT or not arrangement.placements.has(p):
		return
	arrangement.remove(p)
	Game.sfx("remove")


func _on_drag_refused(_card: ClipCard) -> void:
	Game.sfx("deny")
	toast("这张已经放上轨道了：一场只能放一次")


## 编排变了：段落的要求、卡片的“已放上”、轨道头写的、唱片箱的计数、预览跟着变。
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


## 编排时的预览（调试面板“编排时预览”开着）：每段下面写这样摆会凑成的组合、算到的规则和大概的分（不算机率），
## 会扣分的 Clip 套红框。没开就空着。
func _show_previews() -> void:
	if mode != Mode.EDIT:
		return
	if not Game.preview:
		for cell: SegmentCell in _cells:
			cell.clear()
		_grid.set_warned([])
		return
	var r: Scorer.Result = Scorer.evaluate(level, arrangement.placements, Game.rulebook(), 0, false)
	var warned: Array = []
	for i: int in _cells.size():
		var seg: Scorer.SegmentResult = r.segments[i]
		_cells[i].preview(seg, Game.drum_by)
		for hit: Scorer.RuleHit in seg.all_hits():
			if hit.points < 0:
				for p: Placement in hit.placements:
					if not warned.has(p):
						warned.append(p)
	_grid.set_warned(warned)


func _on_options_changed() -> void:
	_perf.set_speed(Game.speed)
	_preview.pitch_scale = 1.0
	if Game.one_use and _drop_repeats() > 0:
		toast("一场只能放一次：同一张多放的拿掉了")
	for id: StringName in _rule_rows:
		var row: RuleRow = _rule_rows[id]
		row.show_rule(row.rule, Game.drum_by, Game.penalty_scale)
	if mode == Mode.EDIT:
		_meter.setup(level.target)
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
		toast("先从唱片箱把 Clip 拖进格子里")
		return
	_stop_listening()
	mode = Mode.PLAY
	_reset_staging()
	_grid.set_warned([])
	_perf.start(level, arrangement.placements, Game.rulebook(), randi())
	last_result = _perf.result
	banked = 0
	_meter.setup(level.target)
	_grid.locked = true
	for card: ClipCard in _cards:
		card.locked = true
	for cell: SegmentCell in _cells:
		cell.clear()
	for head: SectionHead in _sections:
		head.reset(arrangement.section_met(head.section))
	_play.text = "■  停止"
	_play.theme_type_variation = &"StopButton"
	_playhead.visible = true
	_update_playhead()


## 回到编排（演奏到一半按停止、结果面板的“回去改编排”）。编排留着。
func back_to_edit() -> void:
	if _perf.running:
		_perf.stop()
	_perf.player.stop()
	mode = Mode.EDIT
	_reset_staging()
	_result.close()
	_grid.locked = false
	_grid.now_slot = -1
	for card: ClipCard in _cards:
		card.locked = false
	for head: TrackHead in _heads:
		head.reset()
	for head: SectionHead in _sections:
		head.reset(arrangement.section_met(head.section))
	for c: Node in _float_layer.get_children():
		c.queue_free()
	_play.text = "▶  演奏"
	_play.theme_type_variation = &"PlayButton"
	_show_idle()
	_on_arrangement_changed()


func _fresh() -> void:
	back_to_edit()
	arrangement.clear()


## 停掉还没放的结算（换一次演奏的编号：排着的、飞着的都不再算）。
func _reset_staging() -> void:
	_play_id += 1
	_queue.clear()
	_queue_busy = false
	_pending = 0


func _process(_delta: float) -> void:
	if mode == Mode.PLAY:
		_update_playhead()


func _update_playhead() -> void:
	var x: float = clampf(_perf.bar_position() * StudioGrid.BAR_W, 0.0, _grid.size.x)
	_playhead.position.x = x - _playhead.size.x * 0.5
	_ruler.head_x = x


func _on_beat(index: int) -> void:
	@warning_ignore("integer_division")
	var bar: int = index / GigClock.BEATS_PER_BAR
	var downbeat: bool = index % GigClock.BEATS_PER_BAR == 0
	var strength: float = 1.0 if downbeat else 0.45
	_grid.pulse(bar, strength)
	for p: Placement in arrangement.playing_at(bar):
		_heads[p.track].blink(_part_color(p.clip), strength)
	if downbeat:
		_ruler.now_bar = bar
		_bar_now.text = "%d / %d" % [bar + 1, level.bars]
		Fx.pop(_bar_now, 1.15, 0.2)


## 一段开始：这一段亮框、轨道头写着正在响的 Clip；“接”的规则排进去放。
func _on_segment_started(seg: Scorer.SegmentResult) -> void:
	_grid.now_slot = seg.slot
	_cells[seg.slot].set_now(true)
	for i: int in _heads.size():
		var p: Placement = arrangement.at(i, seg.slot)
		_heads[i].show_summary(p.clip.title if p else "—")
	if seg.entry.is_empty():
		return
	var steps: Array[Callable] = [_boundary_step.bind(seg)]
	for i: int in seg.entry.size():
		steps.append(_entry_step.bind(seg, seg.entry[i], i))
	_enqueue(steps)


## 一小节放完：每个 Clip 的分飘起来，金币飞进分数条（到了才进分），这一段的格子先加上。
func _on_bar_done(bar: int, seg: Scorer.SegmentResult) -> void:
	if seg.clips.is_empty():
		return
	var origin: Vector2 = _to_float(_grid.get_global_transform_with_canvas().origin)
	var head: Vector2 = _to_float(_meter.head_global())
	for i: int in seg.clips.size():
		var cs: Scorer.ClipScore = seg.clips[i]
		var at := Vector2((bar + 0.5) * StudioGrid.BAR_W, cs.placement.track * StudioGrid.TRACK_H + CLIP_PLATE_Y)
		_plate(RuleData.points_text(cs.value), origin + at, FloatPlate.Look.SCORE, 22.0)
		if cs.value > 0:
			var coin: Coin = coin_scene.instantiate()
			_float_layer.add_child(coin)
			coin.fly(origin + at + Vector2(0.0, 24.0), head, 0.04 * i, COIN_TIME)
	_cells[seg.slot].add_score(seg.base)
	Game.sfx("tick", -6.0, 1.0 + clampf(seg.base / 40.0, 0.0, 0.6))
	_later(COIN_TIME + 0.04 * (seg.clips.size() - 1) + 0.05, _coins_landed.bind(seg.base))


func _coins_landed(n: int) -> void:
	Game.sfx("coin", -8.0, 1.0 + clampf(n / 60.0, 0.0, 0.5))
	_bank(n)


## 一段放完：组合、规则、段落要求一条一条排进去放，最后这一段的格子定下来。
func _on_segment_done(seg: Scorer.SegmentResult) -> void:
	var steps: Array[Callable] = []
	var k: int = 0
	if seg.combo or seg.genre_combo or seg.extra() != 0:
		steps.append(_combo_step.bind(seg, k))
		k += 1
	for hit: Scorer.RuleHit in seg.hits:
		steps.append(_hit_step.bind(seg, hit, k))
		k += 1
	if seg.section and seg.section.has_need():
		steps.append(_need_step.bind(seg))
	steps.append(_settle_step.bind(seg))
	_enqueue(steps)


func _boundary_step(seg: Scorer.SegmentResult) -> void:
	_grid.flash_boundary(seg.slot, seg.entry_points() >= 0)


## 一条“接”的规则：横幅打在两段之间那条线上（从下往上排）。
func _entry_step(seg: Scorer.SegmentResult, hit: Scorer.RuleHit, k: int) -> void:
	var grid_top: Vector2 = _grid.get_global_rect().position
	var at: Vector2 = grid_top + Vector2(seg.slot * StudioGrid.SLOT_W, _grid.size.y - BANNER_TOP - (k % 6) * BANNER_GAP)
	_rule_hit(seg, hit, at)


func _hit_step(seg: Scorer.SegmentResult, hit: Scorer.RuleHit, k: int) -> void:
	_rule_hit(seg, hit, _column_point(seg.slot, k))


## 算到一条规则：横幅、牵涉到的 Clip 亮一下（加分）/ 红框抖一下（扣分）、规则表那一行亮、这一段的格子冒小牌子、进分。
func _rule_hit(seg: Scorer.SegmentResult, hit: Scorer.RuleHit, at: Vector2) -> void:
	var text: String = RuleChip.hit_text(hit)
	var bad: bool = hit.points < 0
	_banner(text, at, FloatPlate.Look.BAD_BIG if bad else FloatPlate.Look.GOOD_BIG)
	for p: Placement in hit.placements:
		var view: ClipBlock = _grid.view_of(p)
		if view:
			if bad:
				view.hurt()
			else:
				view.cheer()
	var row: RuleRow = _rule_rows.get(hit.rule.id)
	if row:
		row.flash()
	Fx.pop(_tabs[hit.rule.group()] as Control, 1.2, 0.2)
	var cell: SegmentCell = _cells[seg.slot]
	cell.add_chip(text, hit.points, SegmentCell.rule_tip(hit.rule, Game.drum_by))
	cell.add_score(hit.points)
	if bad:
		var harsh: bool = hit.rule.kind in [RuleData.Kind.HARD_CUT, RuleData.Kind.DEAD_AIR, RuleData.Kind.LEADS_NOWHERE]
		Game.sfx("scratch" if harsh else "clash", -3.0)
		Fx.shake(cell, Fx.SHAKE_SMALL)
	else:
		Game.sfx("bonus", -4.0, 1.0 + clampf(hit.points / 100.0, 0.0, 0.4))
	_bank(hit.points)


## 组合和倍数：金色的大横幅，组合表那一行亮，进分（比一小节一小节进的多出来的那些）。
func _combo_step(seg: Scorer.SegmentResult, k: int) -> void:
	var cell: SegmentCell = _cells[seg.slot]
	cell.show_combo(seg)
	var words: PackedStringArray = []
	for w: String in [SegmentCell.combo_text(seg), SegmentCell.mult_text(seg)]:
		if w != "":
			words.append(w)
	var extra: int = seg.extra()
	if extra != 0:
		words.append(RuleData.points_text(extra))
	_banner("  ".join(words), _column_point(seg.slot, k), FloatPlate.Look.BIG, 0.8, 1.35)
	for c: ComboData in [seg.combo, seg.genre_combo]:
		if c and _combo_rows.has(c.id):
			(_combo_rows[c.id] as ComboRow).flash()
	if seg.combo or seg.genre_combo:
		Fx.pop(_tabs[RuleData.Group.STACK] as Control, 1.2, 0.2)
	cell.add_score(extra)
	Game.sfx("combo", -3.0)
	_bank(extra)


## 段落要求：段落那块变绿 / 变红，横幅打在段落上，格子冒“达成 +N / 没达成 −N”，进分。
func _need_step(seg: Scorer.SegmentResult) -> void:
	var head: SectionHead = _sections[level.sections.find(seg.section)]
	head.settle(seg.met)
	var text: String = SegmentCell.need_text(seg)
	_banner(text, head.get_global_rect().get_center(), FloatPlate.Look.GOOD_BIG if seg.met else FloatPlate.Look.BAD_BIG, 0.8)
	var cell: SegmentCell = _cells[seg.slot]
	cell.add_chip(text, seg.need_delta if seg.need_delta != 0 else (1 if seg.met else -1), head.tooltip_text)
	cell.add_score(seg.need_delta)
	Game.sfx("section_ok" if seg.met else "section_fail", -2.0)
	_bank(seg.need_delta)


## 这一段结算完：格子按分数的正负换颜色；分很多时画面震一下、闪一下、在格子上爆一团金色的粒子。
func _settle_step(seg: Scorer.SegmentResult) -> void:
	var cell: SegmentCell = _cells[seg.slot]
	cell.settle(seg.total)
	var center: Vector2 = _to_float(cell.get_global_rect().get_center())
	if seg.total >= BIG_SEGMENT:
		Fx.quake(_margin, clampf(seg.total / 30.0, 6.0, 14.0))
		_flash_screen(0.22)
		_burst(center, GOLD, 56)
		Game.sfx("bonus", -1.0, 1.3)
	elif seg.total < 0:
		_burst(center, RED, 24, 0.6)


func _on_reached() -> void:
	if mode != Mode.PLAY:
		return
	var at: Vector2 = _to_float(_meter.notch_global())
	_burst(at, GOLD, 72, 1.2)
	_banner("过了通关线！", at + Vector2(0.0, 64.0), FloatPlate.Look.GOOD_BIG, 1.0, 1.4)
	_flash_screen(0.18)
	Game.sfx("goal")


func _on_finished() -> void:
	var id: int = _play_id
	_grid.now_slot = -1
	_ruler.now_bar = -1
	_playhead.visible = false
	_ruler.head_x = -1.0
	# 排着的结算、飞着的金币都放完再出结果
	while _queue_busy or _pending > 0:
		await get_tree().process_frame
		if id != _play_id:
			return
	await get_tree().create_timer(RESULT_DELAY).timeout
	if id != _play_id or mode != Mode.PLAY:
		return
	mode = Mode.RESULT
	_result.open(level, last_result)
	Game.sfx("win" if last_result.total >= level.target else "lose")


## 分数条加上 n。
func _bank(n: int) -> void:
	if n == 0:
		return
	banked += n
	_meter.add(n)


## 结算排着队一条一条放（每条隔 STEP 秒）。停了（_play_id 变了）就不放了。
func _enqueue(steps: Array[Callable]) -> void:
	_queue.append_array(steps)
	if not _queue_busy:
		_run_queue()


func _run_queue() -> void:
	_queue_busy = true
	var id: int = _play_id
	while not _queue.is_empty():
		var step: Callable = _queue.pop_front()
		step.call()
		await get_tree().create_timer(STEP).timeout
		if id != _play_id:
			return
	_queue_busy = false


## delay 秒以后做 step（停了就不做）。
func _later(delay: float, step: Callable) -> void:
	var id: int = _play_id
	_pending += 1
	await get_tree().create_timer(delay).timeout
	if id != _play_id:
		return
	_pending -= 1
	step.call()


## 结算都放完了没有（自测用）。
func staging_idle() -> bool:
	return not _queue_busy and _pending == 0


func _show_idle() -> void:
	_bar_now.text = "– / %d" % level.bars
	banked = 0
	_meter.setup(level.target)
	_playhead.visible = false
	_ruler.now_bar = -1
	_ruler.head_x = -1.0


# ---------- 提示、飘字、横幅、粒子 ----------

func toast(text: String) -> void:
	var rect: Rect2 = (%TopBar as Control).get_global_rect()
	_toast.toast(text, Vector2(rect.get_center().x, rect.end.y + 14.0))


func _plate(text: String, at: Vector2, look: FloatPlate.Look, rise: float, above: bool = false) -> void:
	var plate: FloatPlate = plate_scene.instantiate()
	_float_layer.add_child(plate)
	plate.pop_up(text, at, look, rise, above)


## 横幅（at：画面坐标，横幅的中心）。
func _banner(text: String, at: Vector2, look: FloatPlate.Look, hold: float = 0.7, peak: float = 1.25) -> void:
	var plate: FloatPlate = plate_scene.instantiate()
	_float_layer.add_child(plate)
	plate.banner(text, _to_float(at), look, hold, peak)


## 第 slot 段那一列的第 k 条横幅放在哪（画面坐标）：列的正中，从上往下排。
func _column_point(slot: int, k: int) -> Vector2:
	var grid_top: Vector2 = _grid.get_global_rect().position
	return grid_top + Vector2((slot + 0.5) * StudioGrid.SLOT_W, BANNER_TOP + (k % 6) * BANNER_GAP)


func _burst(at: Vector2, color: Color, amount: int = 0, spread: float = 1.0) -> void:
	var burst: Burst = burst_scene.instantiate()
	_float_layer.add_child(burst)
	burst.fire(at, color, amount, spread)


## 整个画面闪一下（盖一层亮色，很快淡掉）。
func _flash_screen(strength: float) -> void:
	if _flash_tween:
		_flash_tween.kill()
	_flash.color.a = strength
	_flash_tween = create_tween()
	_flash_tween.tween_property(_flash, "color:a", 0.0, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## 画面坐标 → 飘字层的坐标。
func _to_float(global: Vector2) -> Vector2:
	return _float_layer.get_global_transform_with_canvas().affine_inverse() * global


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

## 摆好的示例编排：一路加分、不扣分（Demos.GOOD）。
func demo_good() -> void:
	_demo(Demos.GOOD)


## 会扣分的示例编排：把扣分的规则都踩一遍（Demos.BAD）。
func demo_bad() -> void:
	_demo(Demos.BAD)


func _demo(rows: Array) -> void:
	if mode != Mode.EDIT:
		back_to_edit()
	Demos.place(arrangement, crate, rows)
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


func cell_at(slot: int) -> SegmentCell:
	return _cells[slot]


func section_head(i: int) -> SectionHead:
	return _sections[i]


func track_head(i: int) -> TrackHead:
	return _heads[i]


func combo_row(id: StringName) -> ComboRow:
	return _combo_rows.get(id)


func rule_row(id: StringName) -> RuleRow:
	return _rule_rows.get(id)


func rule_page(i: int) -> Control:
	return _rule_pages[i]


func rule_tab(i: int) -> Button:
	return _tabs[i]


func grid_view() -> StudioGrid:
	return _grid


func score_meter() -> ScoreMeter:
	return _meter


func result_panel() -> ResultPanel:
	return _result


func toast_plate() -> FloatPlate:
	return _toast


func gig_clock() -> GigClock:
	return _perf
