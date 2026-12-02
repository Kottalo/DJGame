extends SceneTree
## 估一场的分数范围（定目标分用）：随便摆的编排能拿几分、用心摆（爬山搜索）大概能拿几分。
## 用法：Godot --headless --path . -s res://tools/level_sim.gd [-- level_01 [one_use|reuse]]
## 唱片箱用开局的那箱；机率类的特效按几个 seed 平均。

const RANDOM_RUNS := 400
const CLIMB_RUNS := 6
const CLIMB_STEPS := 3000
const SEEDS := [1, 2, 3, 4, 5, 6]

var _level: LevelData
var _crate: Array[ClipData] = []
var _combos: Array[ComboData] = []
var _one_use: bool = true
var _rng := RandomNumberGenerator.new()


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var level_id: String = args[0] if args.size() > 0 else "level_01"
	_one_use = not (args.size() > 1 and args[1] == "reuse")
	_level = load("res://data/levels/%s.tres" % level_id)
	_crate = (load("res://data/starter_crate.tres") as CrateData).clips
	for f: String in ResourceLoader.list_directory("res://data/combos/"):
		if f.ends_with(".tres"):
			_combos.append(load("res://data/combos/" + f))
	_rng.seed = 12345
	var scores: Array[float] = []
	for i: int in RANDOM_RUNS:
		scores.append(_score(_random()))
	scores.sort()
	print("[sim] %s（%s）随便摆 %d 次：平均 %.0f，中位 %.0f，前 10%% %.0f，最高 %.0f" % [level_id, "每张一次" if _one_use else "随便放几次",
		RANDOM_RUNS, _mean(scores), scores[scores.size() / 2], scores[int(scores.size() * 0.9)], scores[-1]])
	var best: float = 0.0
	var best_plan: Array[Placement] = []
	for run: int in CLIMB_RUNS:
		var plan: Array[Placement] = _climb()
		var s: float = _score(plan)
		print("[sim] 爬山第 %d 次：%.0f" % [run + 1, s])
		if s > best:
			best = s
			best_plan = plan
	print("[sim] 用心摆的最好：%.0f" % best)
	for p: Placement in best_plan:
		print("  第 %d 轨 第 %2d–%2d 小节  %s" % [p.track + 1, p.start + 1, p.end(), p.clip.title])
	quit()


func _mean(a: Array[float]) -> float:
	var s: float = 0.0
	for v: float in a:
		s += v
	return s / maxf(1.0, a.size())


func _score(plan: Array[Placement]) -> float:
	var sum: float = 0.0
	for seed: int in SEEDS:
		sum += Scorer.evaluate(_level, plan, _combos, seed).total
	return sum / SEEDS.size()


## 每张卡随便找个放得下的地方（放不下就不放）；能重复放时随便放 N 次。
func _random() -> Array[Placement]:
	var a := Arrangement.new(_level)
	var cards: Array[int] = []
	if _one_use:
		for i: int in _crate.size():
			cards.append(i)
	else:
		for i: int in 40:
			cards.append(_rng.randi_range(0, _crate.size() - 1))
	for card: int in cards:
		var clip: ClipData = _crate[card]
		for attempt: int in 12:
			var t: int = _rng.randi_range(0, _level.tracks - 1)
			var s: int = _rng.randi_range(0, _level.bars - clip.bars)
			if a.place(clip, t, s, card):
				break
	return a.placements


## 爬山：从随便摆的开始，每一步随机改一处（挪一张 / 拿掉一张 / 放一张没放的），分数不降就留着。
func _climb() -> Array[Placement]:
	var a := Arrangement.new(_level)
	for p: Placement in _random():
		a.place(p.clip, p.track, p.start, p.card)
	var current: float = _score(a.placements)
	for step: int in CLIMB_STEPS:
		var undo: Callable
		var roll: float = _rng.randf()
		if roll < 0.6 and not a.placements.is_empty():
			var p: Placement = a.placements[_rng.randi_range(0, a.placements.size() - 1)]
			var old_t: int = p.track
			var old_s: int = p.start
			if not a.move(p, _rng.randi_range(0, _level.tracks - 1), _rng.randi_range(0, _level.bars - p.clip.bars)):
				continue
			undo = func() -> void: a.move(p, old_t, old_s)
		elif roll < 0.75 and not a.placements.is_empty():
			var p: Placement = a.placements[_rng.randi_range(0, a.placements.size() - 1)]
			a.remove(p)
			undo = func() -> void: a.placements.append(p)
		else:
			var card: int = _rng.randi_range(0, _crate.size() - 1)
			if _one_use and a.card_uses(card) > 0:
				continue
			var clip: ClipData = _crate[card]
			var p: Placement = a.place(clip, _rng.randi_range(0, _level.tracks - 1), _rng.randi_range(0, _level.bars - clip.bars), card)
			if p == null:
				continue
			undo = func() -> void: a.remove(p)
		var s: float = _score(a.placements)
		if s >= current:
			current = s
		else:
			undo.call()
	return a.placements
