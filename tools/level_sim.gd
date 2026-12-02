extends SceneTree
## 估一场的分数范围（定通关线用）：随便摆的编排能拿几分、用心摆（爬山搜索）大概能拿几分，两套示例编排几分。
## 用法：Godot --headless --path . -s res://tools/level_sim.gd [-- level_01 [one_use|reuse] [groove|genre|any] [扣分力度]]
## 唱片箱用开局的那箱；机率类的特效按几个 seed 平均。用心摆的那套会打出每一段的分和算到的规则，看看最好的摆法踩不踩扣分。

const RANDOM_RUNS := 400
const CLIMB_RUNS := 6
const CLIMB_STEPS := 2500
const SEEDS := [1, 2, 3, 4, 5, 6]

var _level: LevelData
var _crate: Array[ClipData] = []
var _book: Scorer.Rulebook
var _one_use: bool = true
var _rng := RandomNumberGenerator.new()


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var level_id: String = args[0] if args.size() > 0 else "level_01"
	_one_use = not (args.size() > 1 and args[1] == "reuse")
	var drum_by: StringName = StringName(args[2]) if args.size() > 2 else &"groove"
	var scale: float = float(args[3]) if args.size() > 3 else 1.0
	_level = load("res://data/levels/%s.tres" % level_id)
	_crate = (load("res://data/starter_crate.tres") as CrateData).clips
	var combos: Array[ComboData] = []
	for f: String in ResourceLoader.list_directory("res://data/combos/"):
		if f.ends_with(".tres"):
			combos.append(load("res://data/combos/" + f))
	var rules: Array[RuleData] = []
	for f: String in ResourceLoader.list_directory("res://data/rules/"):
		if f.ends_with(".tres"):
			rules.append(load("res://data/rules/" + f))
	_book = Scorer.Rulebook.new(combos, rules, drum_by, scale)
	print("[sim] %s · %s · 鼓打架按 %s · 扣分 ×%s · 通关线 %d" % [level_id, "每张一次" if _one_use else "随便放几次", drum_by, scale, _level.target])
	for demo: Array in [["好的示例", Demos.GOOD], ["会扣分的示例", Demos.BAD]]:
		var a := Arrangement.new(_level)
		Demos.place(a, _crate, demo[1])
		print("[sim] %s：%.0f" % [demo[0], _score(a.placements)])
	_rng.seed = 12345
	var scores: Array[float] = []
	var penalties: Array[float] = []
	for i: int in RANDOM_RUNS:
		var plan: Array[Placement] = _random()
		scores.append(_score(plan))
		penalties.append(Scorer.evaluate(_level, plan, _book, 1).rules(-1))
	scores.sort()
	print("[sim] 随便摆 %d 次：平均 %.0f，中位 %.0f，前 10%% %.0f，最高 %.0f；平均扣 %.0f" % [RANDOM_RUNS, _mean(scores),
		scores[scores.size() / 2], scores[int(scores.size() * 0.9)], scores[-1], _mean(penalties)])
	var best: float = -INF
	var best_plan: Array[Placement] = []
	for run: int in CLIMB_RUNS:
		var plan: Array[Placement] = _climb()
		var s: float = _score(plan)
		print("[sim] 爬山第 %d 次：%.0f" % [run + 1, s])
		if s > best:
			best = s
			best_plan = plan
	print("[sim] 用心摆的最好：%.0f" % best)
	_print_plan(best_plan)
	quit()


func _print_plan(plan: Array[Placement]) -> void:
	var r: Scorer.Result = Scorer.evaluate(_level, plan, _book, 1)
	for s: Scorer.SegmentResult in r.segments:
		var names: PackedStringArray = []
		for p: Placement in Scorer.column(plan, s.slot):
			names.append("%d:%s" % [p.track + 1, p.clip.title])
		var hits: PackedStringArray = []
		for h: Scorer.RuleHit in s.all_hits():
			hits.append("%s %s" % [h.title(), RuleData.points_text(h.points)])
		print("  %s  [%s]  音乐 %d（%s）  规则 %s  要求 %s  = %d" % [s.section.title() if s.section else "?", " ".join(names), s.music,
			_combo_names(s), " ".join(hits), RuleData.points_text(s.need_delta), s.total])


func _combo_names(s: Scorer.SegmentResult) -> String:
	var names: PackedStringArray = []
	for c: ComboData in [s.combo, s.genre_combo]:
		if c:
			names.append(c.title)
	if s.mult != 1.0:
		names.append("×%s" % ClipData._num(s.mult))
	return "·".join(names)


func _mean(a: Array[float]) -> float:
	var s: float = 0.0
	for v: float in a:
		s += v
	return s / maxf(1.0, a.size())


func _score(plan: Array[Placement]) -> float:
	var sum: float = 0.0
	for seed: int in SEEDS:
		sum += Scorer.evaluate(_level, plan, _book, seed).total
	return sum / SEEDS.size()


## 随便摆：随便挑几张（一场只能放一次时 8–15 张，能重复放时 8–16 个），各放进一个随便的空格子。
func _random() -> Array[Placement]:
	var a := Arrangement.new(_level)
	var cards: Array[int] = []
	if _one_use:
		for i: int in _crate.size():
			cards.append(i)
		_shuffle(cards)
		cards.resize(_rng.randi_range(8, _crate.size()))
	else:
		for i: int in _rng.randi_range(8, _level.tracks * _level.slots()):
			cards.append(_rng.randi_range(0, _crate.size() - 1))
	for card: int in cards:
		var empty: Array[Vector2i] = _empty_cells(a)
		if empty.is_empty():
			break
		var cell: Vector2i = empty[_rng.randi_range(0, empty.size() - 1)]
		a.place(_crate[card], cell.x, cell.y, card)
	return a.placements


func _empty_cells(a: Arrangement) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for t: int in _level.tracks:
		for s: int in _level.slots():
			if a.at(t, s) == null:
				out.append(Vector2i(t, s))
	return out


func _shuffle(list: Array[int]) -> void:
	for i: int in range(list.size() - 1, 0, -1):
		var j: int = _rng.randi_range(0, i)
		var tmp: int = list[i]
		list[i] = list[j]
		list[j] = tmp


## 爬山：从随便摆的开始，每一步随机改一处（挪一张到别的格子、有 Clip 就互换 / 拿掉一张 / 放一张没放的），分数不降就留着。
func _climb() -> Array[Placement]:
	var a := Arrangement.new(_level)
	for p: Placement in _random():
		a.place(p.clip, p.track, p.slot, p.card)
	var current: float = _score(a.placements)
	for step: int in CLIMB_STEPS:
		var undo: Callable
		var roll: float = _rng.randf()
		if roll < 0.6 and not a.placements.is_empty():
			var p: Placement = a.placements[_rng.randi_range(0, a.placements.size() - 1)]
			var old := Vector2i(p.track, p.slot)
			var to := Vector2i(_rng.randi_range(0, _level.tracks - 1), _rng.randi_range(0, _level.slots() - 1))
			if to == old:
				continue
			a.move(p, to.x, to.y)
			undo = func() -> void: a.move(p, old.x, old.y)
		elif roll < 0.75 and not a.placements.is_empty():
			var p: Placement = a.placements[_rng.randi_range(0, a.placements.size() - 1)]
			a.remove(p)
			undo = func() -> void: a.placements.append(p)
		else:
			var card: int = _rng.randi_range(0, _crate.size() - 1)
			if _one_use and a.card_uses(card) > 0:
				continue
			var empty: Array[Vector2i] = _empty_cells(a)
			if empty.is_empty():
				continue
			var cell: Vector2i = empty[_rng.randi_range(0, empty.size() - 1)]
			var p: Placement = a.place(_crate[card], cell.x, cell.y, card)
			undo = func() -> void: a.remove(p)
		var s: float = _score(a.placements)
		if s >= current:
			current = s
		else:
			undo.call()
	return a.placements
