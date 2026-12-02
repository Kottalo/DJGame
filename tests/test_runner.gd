extends Node
## 规则测试（不开画面）：数据齐不齐、编排（放进格子、挪、互换、拿掉）、结算（基础分、特效、组合、叠 / 接 / 位置的规则、段落要求）、
## 两套示例编排、拼声音、波形。
## 用法：Godot --headless --path . res://tests/test_runner.tscn
## 全部通过退出码 0，有失败的退出码 1（失败的一条一条打出来）。

var _passed: int = 0
var _failed: PackedStringArray = []


func _ready() -> void:
	_test_data()
	_test_arrangement()
	_test_effects()
	_test_combos_and_needs()
	_test_stack_rules()
	_test_chain_rules()
	_test_place_rules()
	_test_totals()
	_test_demos()
	_test_mixdown()
	_test_waveform()
	print("[test] 通过 %d 条，失败 %d 条" % [_passed, _failed.size()])
	for f: String in _failed:
		print("[test] ✗ ", f)
	get_tree().quit(0 if _failed.is_empty() else 1)


func _check(ok: bool, what: String) -> void:
	if ok:
		_passed += 1
	else:
		_failed.append(what)


func _eq(got: Variant, want: Variant, what: String) -> void:
	_check(got == want, "%s：得到 %s，应该是 %s" % [what, str(got), str(want)])


func _clip(id: String) -> ClipData:
	return load("res://data/clips/%s.tres" % id)


func _rule(id: String) -> RuleData:
	return load("res://data/rules/%s.tres" % id)


func _level() -> LevelData:
	return load("res://data/levels/level_01.tres")


func _p(id: String, track: int, slot: int) -> Placement:
	return Placement.new(_clip(id), track, slot)


## 只在测试里用的 Clip：现在没有 Clip 带着的特效（机率翻倍）拿它来查。
func _fake(title: String, value: int, effect: ClipData.Effect, amount: float, chance: float = 0.0) -> ClipData:
	var c: ClipData = _clip("warm_pad").duplicate()
	c.id = StringName("test_" + title)
	c.title = title
	c.value = value
	c.effect = effect
	c.amount = amount
	c.chance = chance
	return c


## 只有这几条规则的结算规则（组合要不要算：with_combos）。
func _book(ids: Array, drum_by: StringName = &"groove", scale: float = 1.0, with_combos: bool = false) -> Scorer.Rulebook:
	var rules: Array[RuleData] = []
	for id: String in ids:
		rules.append(_rule(id))
	var combos: Array[ComboData] = Game.combos if with_combos else ([] as Array[ComboData])
	return Scorer.Rulebook.new(combos, rules, drum_by, scale)


func _eval(placements: Array[Placement], book: Scorer.Rulebook, seed: int = 1) -> Scorer.Result:
	return Scorer.evaluate(_level(), placements, book, seed)


## 第 slot 段算到的规则：[[id, 分], ...]（先“接”的，再“叠 / 位置”的）。
func _hits(placements: Array[Placement], book: Scorer.Rulebook, slot: int) -> Array:
	var out: Array = []
	for h: Scorer.RuleHit in _eval(placements, book).segments[slot].all_hits():
		out.append([String(h.rule.id), h.points])
	return out


# ---------------------------------------------------------------- 数据

func _test_data() -> void:
	_eq(Game.parts.size(), 7, "音部数（Vocal 拿掉了）")
	_check(not Game.parts.has(&"vocal"), "没有 Vocal")
	_eq(Game.genres.size(), 6, "风格数")
	_eq(Game.combos.size(), 9, "组合数")
	_eq(Game.rules.size(), 19, "规则数")
	_eq(Game.crate.size(), 14, "开局唱片箱 14 张")
	var level: LevelData = Game.level
	_check(level != null, "有第 1 场")
	_eq(level.tracks, 4, "第 1 场 4 轨")
	_eq(level.slots(), 4, "第 1 场 4 段")
	_eq(level.sections.size(), 4, "第 1 场 4 个段落")
	for i: int in level.sections.size():
		var s: SectionData = level.sections[i]
		_eq(s.bars, ClipData.BARS, "段落 %d 是 4 小节" % i)
		_eq(s.slot(), i, "段落 %d 在第 %d 列" % [i, i])
		_eq(level.section_of(i), s, "第 %d 段的段落" % i)
	for c: ClipData in Game.crate:
		_check(Game.parts.has(c.part), "%s 的音部 %s 存在" % [c.id, c.part])
		_check(Game.genres.has(c.genre), "%s 的风格 %s 存在" % [c.id, c.genre])
		if c.part == &"drum":
			_check(ClipData.GROOVES.has(c.groove), "%s 有节奏型" % c.id)
		else:
			_eq(c.groove, &"", "%s 不是鼓，没有节奏型" % c.id)
		_check(Mixdown.usable(c.audio), "%s 的声音是 16 位 PCM（导入时没压缩）" % c.id)
		if Mixdown.usable(c.audio):
			var n: int = Mixdown.bar_bytes(c.audio, LevelData.BPM)
			_eq(c.audio.mix_rate, 44100, "%s 的采样率" % c.id)
			_check(c.audio.stereo, "%s 的声音是立体声" % c.id)
			_eq(c.audio.data.size() % n, 0, "%s 的声音是整数个小节" % c.id)
			_eq(c.audio.data.size() / n, ClipData.BARS + 1, "%s 的声音有 4 小节 + 1 小节尾巴" % c.id)
		if c.effect != ClipData.Effect.NONE:
			_check(c.describe() != "", "%s 有特效说明" % c.id)
		for other: StringName in c.stacks_with:
			var path: String = "res://data/clips/%s.tres" % other
			_check(ResourceLoader.exists(path), "%s 的特例 %s 存在" % [c.id, other])
			if ResourceLoader.exists(path):
				_eq((load(path) as ClipData).part, c.part, "%s 的特例 %s 同音部" % [c.id, other])
	_eq(_clip("sub_bass").describe(), "同一段每多 1 个 Drum：每小节 +1", "次低音的说明")
	_eq(_fake("机率", 3, ClipData.Effect.CHANCE, 2.0, 0.33).describe(), "33% 机率：这一段 ×2", "机率翻倍的说明")
	_eq(_clip("supersaw").describe(), "放在高潮：自己的分 ×2", "超锯齿的说明")
	_eq(_clip("riser").describe(), "下一段 ×2", "升调的说明")
	_eq(_clip("amen_break").groove_title(), "碎拍", "阿门碎拍的节奏型")
	_eq(level.sections[1].need_text(), "Trance · Lead", "铺垫段的要求")
	var groups: Dictionary = {}
	for r: RuleData in Game.rules:
		_check(r.describe() != "", "%s 有说明" % r.id)
		_check(r.points != 0, "%s 有分" % r.id)
		groups[r.group()] = int(groups.get(r.group(), 0)) + 1
		for part: StringName in [r.part, r.part2]:
			if part != &"":
				_check(Game.parts.has(part), "%s 的音部 %s 存在" % [r.id, part])
		for clip_id: StringName in [r.clip, r.clip2]:
			if clip_id != &"":
				_check(ResourceLoader.exists("res://data/clips/%s.tres" % clip_id), "%s 的 Clip %s 存在" % [r.id, clip_id])
		for kind_id: StringName in [r.section, r.section2]:
			if kind_id != &"":
				_check(SectionData.TITLES.has(kind_id), "%s 的段落 %s 存在" % [r.id, kind_id])
	for c: ComboData in Game.combos:
		for p: StringName in c.needs:
			_check(Game.parts.has(p), "组合 %s 的音部 %s 存在" % [c.id, p])
	_eq(groups.get(RuleData.Group.STACK, 0), 4, "叠的规则数")
	_eq(groups.get(RuleData.Group.CHAIN, 0), 6, "接的规则数")
	_eq(groups.get(RuleData.Group.PLACE, 0), 9, "位置的规则数")
	var last_group: int = -1
	for r: RuleData in Game.rules:
		_check(r.group() >= last_group, "规则按类排好（%s）" % r.id)
		last_group = r.group()
	var clash: RuleData = _rule("drum_clash")
	_eq(clash.describe(&"groove"), "同一段里两个节奏型不同的鼓", "鼓打架的说明（按节奏型）")
	_eq(clash.describe(&"genre"), "同一段里两个风格不同的鼓", "鼓打架的说明（按风格）")
	_eq(_rule("detonate").describe(), "升调的下一段放冲击", "引爆的说明")
	_eq(_rule("clean_open").describe(), "前奏只有 Drum、Pad、Arp", "干净开场的说明")
	_eq(_rule("fade_out").describe(), "尾声比高潮少", "收尾渐出的说明")
	_eq(RuleData.points_text(-30), "−30", "扣分写成 −30")
	_eq(RuleData.points_text(25), "+25", "加分写成 +25")


# ---------------------------------------------------------------- 编排

func _test_arrangement() -> void:
	var a := Arrangement.new(_level())
	var four: ClipData = _clip("four_floor")
	var p: Placement = a.place(four, 0, 0, 3)
	_check(p != null, "空格子放得下")
	_eq(p.start, 0, "第 1 段从第 1 小节起")
	_check(a.place(four, 0, 0) == null, "有 Clip 的格子放不下新的")
	_check(a.place(four, 4, 0) == null, "没有第 5 轨")
	_check(a.place(four, 0, 4) == null, "没有第 5 段")
	_check(a.place(four, 0, -1) == null, "没有第 0 段")
	var q: Placement = a.place(_clip("rolling_bass"), 1, 2)
	_eq(q.start, 8, "第 3 段从第 9 小节起")
	_eq(q.end(), 12, "第 3 段放到第 12 小节")
	_check(q.covers(11) and not q.covers(12), "盖住第 9–12 小节")
	_check(a.move(p, 2, 1), "挪到空格子")
	_eq([p.track, p.slot], [2, 1], "挪过去以后在那里")
	_check(a.move(p, 1, 2), "挪到有 Clip 的格子")
	_eq([p.track, p.slot], [1, 2], "挪过去的那个到了新格子")
	_eq([q.track, q.slot], [2, 1], "原来那格的换到了挪走的位置")
	_check(not a.move(p, 0, 7), "挪出界不动")
	_eq([p.track, p.slot], [1, 2], "没挪成还在原来的格子")
	_eq(a.at(2, 1), q, "按格子找得到")
	_eq(a.card_uses(3), 1, "第 3 张用了一次")
	var pad: Placement = a.place(_clip("warm_pad"), 0, 2)
	var col: Array[Placement] = a.column(2)
	_eq(col.size(), 2, "第 3 段有 2 个")
	if col.size() == 2:
		_check(col[0] == pad and col[1] == p, "一段里按轨道从上到下排")
	_eq(a.playing_at(9), col, "第 10 小节响着第 3 段的")
	a.remove(pad)
	_eq(a.column(2).size(), 1, "拿掉以后少一个")
	a.clear()
	_check(a.is_empty(), "清空")


# ---------------------------------------------------------------- 基础分和特效

func _test_effects() -> void:
	var none: Scorer.Rulebook = _book([])
	var r: Scorer.Result = _eval([_p("four_floor", 0, 0)], none)
	var s: Scorer.SegmentResult = r.segments[0]
	_eq(s.base, 3, "四踩鼓一小节 3 分")
	_eq(s.music, 12, "四小节 12 分")
	_eq(r.segments[1].music, 0, "空的一段 0 分")
	_eq(r.total, 12, "总分")
	# 同一段每多一个鼓：工业鼓 +2
	s = _eval([_p("techno_drum", 0, 0), _p("four_floor", 1, 0)], none).segments[0]
	_eq(_value_of(s, "techno_drum"), 4, "工业鼓：同一段多一个鼓 +2")
	# 同一段有贝斯：阿门碎拍 +2
	s = _eval([_p("amen_break", 0, 0), _p("rolling_bass", 1, 0)], none).segments[0]
	_eq(_value_of(s, "amen_break"), 4, "阿门碎拍：同一段有贝斯 +2")
	_eq(_eval([_p("amen_break", 0, 0)], none).segments[0].base, 2, "阿门碎拍：没有贝斯不加")
	# 同一段没有别的贝斯：摇摆贝斯 +3
	_eq(_eval([_p("wobble", 0, 0)], none).segments[0].base, 5, "摇摆贝斯：只有自己 +3")
	s = _eval([_p("wobble", 0, 0), _p("rolling_bass", 1, 0)], none).segments[0]
	_eq(_value_of(s, "wobble"), 2, "摇摆贝斯：有别的贝斯不加")
	# 在高潮 ×N
	_eq(_eval([_p("supersaw", 0, 2)], none).segments[2].base, 4, "超锯齿在高潮 ×2")
	_eq(_eval([_p("supersaw", 0, 1)], none).segments[1].base, 2, "超锯齿在铺垫不翻倍")
	_eq(_eval([_p("impact", 0, 2)], none).segments[2].base, 8, "冲击在高潮 ×4")
	# 别的 Clip 各 +1
	s = _eval([_p("warm_pad", 0, 0), _p("four_floor", 1, 0)], none).segments[0]
	_eq(_value_of(s, "warm_pad"), 1, "暖铺底自己不加")
	_eq(_value_of(s, "four_floor"), 4, "暖铺底让别的 +1")
	# 下一段 ×2
	r = _eval([_p("riser", 0, 1), _p("four_floor", 1, 2)], none)
	_eq(r.segments[2].mult, 2.0, "升调：下一段 ×2")
	_eq(r.segments[2].music, 24, "升调：下一段的音乐分翻倍")
	_eq(r.segments[2].notes, PackedStringArray(["升调 ×2"]), "升调的说明飘出来")
	_eq(r.segments[1].mult, 1.0, "升调自己那一段不翻倍")
	_eq(_eval([_p("riser", 0, 3)], none).total, 4, "升调在最后一段：没有下一段")
	# 机率：同一个 seed 结果一样，换 seed 有时翻倍有时不翻
	# （现在没有 Clip 带这个特效：用测试的 Clip）
	var chop: Array[Placement] = [Placement.new(_fake("机率", 3, ClipData.Effect.CHANCE, 2.0, 0.33), 0, 0)]
	var doubled: int = 0
	for seed: int in 40:
		var a: int = Scorer.evaluate(_level(), chop, none, seed).segments[0].music
		_eq(a, Scorer.evaluate(_level(), chop, none, seed).segments[0].music, "同一个 seed 结果一样（%d）" % seed)
		_check(a == 12 or a == 24, "机率翻倍：12 或 24（%d）" % a)
		if a == 24:
			doubled += 1
	_check(doubled > 5 and doubled < 25, "机率翻倍：40 次里翻倍 %d 次（33%%）" % doubled)
	_eq(Scorer.evaluate(_level(), chop, none, 3, false).segments[0].mult, 1.0, "不算机率（编排时预览）")


func _value_of(s: Scorer.SegmentResult, id: String) -> int:
	for cs: Scorer.ClipScore in s.clips:
		if cs.placement.clip.id == StringName(id):
			return cs.value
	return -999


# ---------------------------------------------------------------- 组合和段落要求

func _test_combos_and_needs() -> void:
	var combos: Scorer.Rulebook = _book([], &"groove", 1.0, true)
	var s: Scorer.SegmentResult = _eval([_p("four_floor", 0, 0), _p("rolling_bass", 1, 0)], combos).segments[0]
	_eq(s.combo.id if s.combo else &"", &"groove", "鼓 + 贝斯：律动")
	_eq(s.bonus, 50, "律动 +50%")
	_eq(s.base, 6, "一小节 6 分")
	_eq(s.music, 36, "6 × 4 × 1.5")
	_eq(s.extra(), 12, "组合多出来 12 分")
	s = _eval([_p("rolling_bass", 0, 0), _p("supersaw", 1, 0), _p("arp16", 2, 0)], combos).segments[0]
	_eq(s.genre_combo.id if s.genre_combo else &"", &"pure", "3 个 Trance：纯正")
	_check(s.combo == null, "贝斯 + 主音 + 琶音：没有音部组合")
	s = _eval([_p("four_floor", 0, 0), _p("rolling_bass", 1, 0), _p("pluck", 2, 0), _p("warm_pad", 3, 0)], combos).segments[0]
	_eq(s.combo.id if s.combo else &"", &"anthem", "鼓 + 贝斯 + 主音 + 铺底：颂歌（4 轨凑得齐）")
	s = _eval([_p("arp16", 0, 0), _p("stabs", 1, 0), _p("warm_pad", 2, 0)], combos).segments[0]
	_eq(s.combo.id if s.combo else &"", &"ambient", "琶音 + 和弦 + 铺底：氛围（比和声好）")
	# 铺垫要 Trance Lead：达成 +50%，没达成 −50%
	var none: Scorer.Rulebook = _book([])
	s = _eval([_p("supersaw", 0, 1), _p("four_floor", 1, 1)], none).segments[1]
	_check(s.met, "铺垫有超锯齿：达成")
	_eq(s.music, 20, "铺垫的音乐分（(2 + 3) × 4）")
	_eq(s.need_delta, 10, "达成 +50%")
	_eq(s.total, 30, "铺垫这一段 30 分")
	s = _eval([_p("pluck", 0, 1), _p("four_floor", 1, 1)], none).segments[1]
	_check(not s.met, "铺垫只有 House 的主音：没达成")
	_eq(s.need_delta, -12, "没达成 −50%（24 的一半）")
	s = _eval([_p("supersaw", 0, 2)], none).segments[1]
	_check(not s.met, "超锯齿放在高潮：铺垫没达成")
	_eq(s.need_delta, 0, "铺垫空着：0 的一半还是 0")
	_check(Scorer.section_met(_level().sections[2], [_p("amen_break", 3, 2)]), "高潮有阿门碎拍：达成")
	_check(not Scorer.section_met(_level().sections[2], [_p("amen_break", 3, 1)]), "阿门碎拍放在铺垫：高潮没达成")
	# 规则扣到负的：要求按 0 算
	s = _eval([_p("pluck", 0, 1), _p("supersaw", 1, 1)], _book(["lead_clash"], &"groove", 4.0)).segments[1]
	_eq(s.rule_points(), -60, "两个主音打架 ×4 力度")
	_eq(s.need_delta, 0, "这一段扣成负的：要求加的按 0 算")
	_eq(s.total, s.music - 60, "这一段的分")


# ---------------------------------------------------------------- 叠

func _test_stack_rules() -> void:
	var clash: Scorer.Rulebook = _book(["drum_clash"])
	_eq(_hits([_p("four_floor", 0, 2), _p("amen_break", 1, 2)], clash, 2), [["drum_clash", -30]], "四拍 + 碎拍：鼓打架")
	_eq(_hits([_p("four_floor", 0, 2), _p("techno_drum", 1, 2)], clash, 2), [], "四拍 + 四拍：合得来")
	_eq(_hits([_p("four_floor", 0, 2), _p("amen_break", 1, 2), _p("halftime", 2, 2)], clash, 2), [["drum_clash", -90]], "三个节奏型都不一样：三对打架")
	_eq(_hits([_p("four_floor", 0, 2), _p("techno_drum", 1, 2)], _book(["drum_clash"], &"genre"), 2), [["drum_clash", -30]], "按风格算：House + Techno 打架")
	_eq(_hits([_p("four_floor", 0, 2), _p("techno_drum", 1, 2)], _book(["drum_clash"], &"any"), 2), [["drum_clash", -30]], "任何两个鼓都打架")
	_eq(_hits([_p("four_floor", 0, 2), _p("four_floor", 1, 2)], _book(["drum_clash"], &"any"), 2), [], "同一个鼓叠两次不打架")
	_eq(_hits([_p("four_floor", 0, 2), _p("amen_break", 1, 2)], _book(["drum_clash"], &"groove", 2.0), 2), [["drum_clash", -60]], "扣分力度 ×2")
	_eq(_hits([_p("four_floor", 0, 2), _p("amen_break", 1, 2)], _book(["drum_clash"], &"groove", 0.5), 2), [["drum_clash", -15]], "扣分力度 ×0.5")
	var hit: Scorer.RuleHit = _eval([_p("four_floor", 0, 2), _p("amen_break", 1, 2), _p("halftime", 2, 2)], clash).segments[2].hits[0]
	_eq(hit.count, 3, "打架三对")
	_eq(hit.placements.size(), 3, "牵涉到三个鼓（不重复）")
	_eq(hit.title(), "鼓打架 ×3", "写成“鼓打架 ×3”")
	var crowd: Scorer.Rulebook = _book(["bass_clash", "lead_clash"])
	_eq(_hits([_p("rolling_bass", 0, 0), _p("wobble", 1, 0)], crowd, 0), [["bass_clash", -20]], "两个贝斯：低音打架")
	_eq(_hits([_p("sub_bass", 0, 0), _p("wobble", 1, 0)], crowd, 0), [["bass_clash", -20]], "次低音 + 摇摆贝斯：打架")
	_eq(_hits([_p("rolling_bass", 0, 0), _p("sub_bass", 1, 0)], crowd, 0), [], "次低音 + 滚动贝斯：特例，叠在一起不打架")
	_eq(_hits([_p("rolling_bass", 0, 0), _p("wobble", 1, 0), _p("sub_bass", 2, 0)], crowd, 0), [["bass_clash", -20]], "三个贝斯，两个是特例：多一个")
	_eq(_hits([_p("rolling_bass", 0, 0), _p("rolling_bass", 1, 0)], crowd, 0), [["bass_clash", -20]], "同一张叠两次不是特例")
	_check(Scorer.stacks_ok(_clip("sub_bass"), _clip("rolling_bass")) and Scorer.stacks_ok(_clip("rolling_bass"), _clip("sub_bass")), "特例两边都认")
	_eq(_clip("sub_bass").stack_text(), "能和滚动贝斯叠在一起，不算打架", "特例的说明")
	_eq(_hits([_p("supersaw", 0, 0), _p("pluck", 1, 0)], crowd, 0), [["lead_clash", -15]], "两个主音：旋律打架")
	_eq(_hits([_p("supersaw", 0, 0), _p("rolling_bass", 1, 0)], crowd, 0), [], "一个主音一个贝斯：没事")
	var lock: Scorer.Rulebook = _book(["lock_in"])
	_eq(_hits([_p("halftime", 0, 0), _p("wobble", 1, 0)], lock, 0), [["lock_in", 20]], "Dubstep 的鼓 + Dubstep 的贝斯：咬合")
	_eq(_hits([_p("four_floor", 0, 0), _p("rolling_bass", 1, 0)], lock, 0), [], "风格不一样：不咬合")


# ---------------------------------------------------------------- 接

func _test_chain_rules() -> void:
	var flow: Scorer.Rulebook = _book(["flow"])
	_eq(_hits([_p("rolling_bass", 1, 0), _p("supersaw", 1, 1)], flow, 1), [["flow", 10]], "同一轨前后都是 Trance：顺接")
	_eq(_hits([_p("rolling_bass", 1, 0), _p("supersaw", 2, 1)], flow, 1), [], "不同轨：不算顺接")
	_eq(_hits([_p("rolling_bass", 1, 0), _p("supersaw", 1, 1), _p("riser", 2, 0), _p("arp16", 2, 1)], flow, 1), [["flow", 20]], "两轨顺接")
	_eq(_hits([_p("four_floor", 0, 0), _p("techno_drum", 0, 1)], flow, 1), [], "House 接 Techno：不顺")
	var boom: Scorer.Rulebook = _book(["detonate"])
	_eq(_hits([_p("riser", 0, 1), _p("impact", 3, 2)], boom, 2), [["detonate", 40]], "升调接冲击：引爆")
	_eq(_hits([_p("riser", 0, 0), _p("impact", 3, 2)], boom, 2), [], "隔了一段：不算引爆")
	var r: Scorer.Result = _eval([_p("riser", 0, 1), _p("impact", 3, 2)], boom)
	_eq(r.segments[2].entry.size(), 1, "引爆在这一段开始时结算")
	_eq(r.segments[2].hits.size(), 0, "不在这一段放完时")
	var cut: Scorer.Rulebook = _book(["transition", "hard_cut"])
	_eq(_hits([_p("four_floor", 0, 0), _p("amen_break", 0, 1)], cut, 1), [["hard_cut", -20]], "四拍换碎拍、没有 FX：硬切")
	_eq(_hits([_p("four_floor", 0, 0), _p("amen_break", 0, 1), _p("riser", 3, 0)], cut, 1), [["transition", 25]], "前一段有升调：过渡")
	_eq(_hits([_p("four_floor", 0, 0), _p("amen_break", 0, 1), _p("impact", 3, 1)], cut, 1), [["transition", 25]], "后一段有冲击：过渡")
	_eq(_hits([_p("four_floor", 0, 0), _p("techno_drum", 0, 1)], cut, 1), [], "四拍接四拍：不算换")
	_eq(_hits([_p("four_floor", 0, 0), _p("techno_drum", 0, 1), _p("amen_break", 1, 1)], cut, 1), [], "还有合得来的鼓接着：不算换")
	_eq(_hits([_p("four_floor", 0, 0), _p("pluck", 0, 1)], cut, 1), [], "后一段没鼓：不算换")
	_eq(_hits([_p("four_floor", 0, 0), _p("techno_drum", 0, 1)], _book(["hard_cut"], &"genre"), 1), [["hard_cut", -20]], "按风格算：House 换 Techno 也是硬切")
	var air: Scorer.Rulebook = _book(["dead_air"])
	_eq(_hits([_p("four_floor", 0, 0), _p("pluck", 0, 2)], air, 1), [["dead_air", -40]], "中间空一段：冷场")
	_eq(_hits([_p("four_floor", 0, 0), _p("pluck", 0, 1)], air, 3), [], "最后一段空着：不算冷场")
	_eq(_hits([_p("four_floor", 0, 1)], air, 0), [], "第一段空着：不算冷场")
	_eq(_hits([_p("four_floor", 0, 0), _p("pluck", 0, 3)], air, 2), [["dead_air", -40]], "空两段：每段都算")
	var miss: Scorer.Rulebook = _book(["riser_miss"])
	_eq(_hits([_p("riser", 0, 1), _p("pluck", 0, 2)], miss, 2), [["riser_miss", -30]], "升调后面没有鼓：落空")
	_eq(_hits([_p("riser", 0, 1), _p("amen_break", 0, 2)], miss, 2), [], "升调后面有鼓")
	r = _eval([_p("riser", 0, 3)], miss)
	_eq(r.segments[3].hits.size(), 1, "升调放在最后一段：落空（放完时算）")


# ---------------------------------------------------------------- 位置

func _test_place_rules() -> void:
	var open: Scorer.Rulebook = _book(["clean_open", "blown_open", "early_lead", "busy_open"])
	_eq(_hits([_p("four_floor", 0, 0), _p("warm_pad", 1, 0), _p("arp16", 2, 0)], open, 0), [["clean_open", 20]], "鼓、铺底、琶音开场：干净")
	_eq(_hits([_p("four_floor", 0, 0), _p("pluck", 1, 0)], open, 0), [["early_lead", -15]], "前奏有主音：太早")
	_eq(_hits([_p("impact", 0, 0)], open, 0), [["blown_open", -30]], "前奏放冲击：开场就炸")
	_eq(_hits([_p("four_floor", 0, 0), _p("warm_pad", 1, 0), _p("arp16", 2, 0), _p("techno_drum", 3, 0)], open, 0), [["clean_open", 20], ["busy_open", -20]], "4 轨放满：太满（还是干净）")
	_eq(_hits([], open, 0), [], "前奏空着：什么都不算")
	_eq(_hits([_p("pluck", 0, 1)], open, 1), [], "主音放在铺垫：前奏的规则不管")
	_eq(_hits([_p("riser", 0, 1)], _book(["build_rise"]), 1), [["build_rise", 20]], "铺垫放升调：蓄力")
	var drop: Scorer.Rulebook = _book(["drop_no_drum", "drop_no_bass"])
	_eq(_hits([], drop, 2), [["drop_no_drum", -30], ["drop_no_bass", -20]], "高潮空着：没鼓没低音")
	_eq(_hits([_p("amen_break", 0, 2), _p("wobble", 1, 2)], drop, 2), [], "高潮有鼓有低音")
	var outro: Scorer.Rulebook = _book(["pad_outro", "fade_out"])
	var full: Array[Placement] = [_p("amen_break", 0, 2), _p("wobble", 1, 2), _p("pluck", 2, 2), _p("warm_pad", 0, 3), _p("four_floor", 1, 3)]
	_eq(_hits(full, outro, 3), [["pad_outro", 15], ["fade_out", 20]], "尾声有铺底、比高潮少")
	full.append(_p("stabs", 2, 3))
	_eq(_hits(full, outro, 3), [["pad_outro", 15]], "尾声和高潮一样多：不算渐出")
	_eq(_hits([_p("amen_break", 0, 2)], outro, 3), [], "尾声空着：不算渐出")


# ---------------------------------------------------------------- 加起来

func _test_totals() -> void:
	var book: Scorer.Rulebook = Game.rulebook()
	for rows: Array in [Demos.GOOD, Demos.BAD]:
		var a := Arrangement.new(_level())
		Demos.place(a, Game.crate, rows)
		var r: Scorer.Result = Scorer.evaluate(_level(), a.placements, book, 7)
		var sum: int = 0
		for s: Scorer.SegmentResult in r.segments:
			# 画面上一点一点进的：开始时接的规则、每小节 base、放完时组合多出来的、叠和位置的规则、段落要求
			var banked: int = s.entry_points() + s.base * ClipData.BARS + s.extra() + s.hit_points() + s.need_delta
			_eq(banked, s.total, "第 %d 段一点一点进的加起来等于这一段的分" % s.slot)
			sum += s.total
		_eq(sum, r.total, "每段加起来是总分")
		_eq(r.music() + r.rules() + _needs(r), r.total, "音乐分 + 规则 + 要求 = 总分")
		_eq(r.rules(1) + r.rules(-1), r.rules(), "加分的规则 + 扣分的规则 = 规则")


func _needs(r: Scorer.Result) -> int:
	var n: int = 0
	for s: Scorer.SegmentResult in r.segments:
		n += s.need_delta
	return n


# ---------------------------------------------------------------- 示例编排

func _test_demos() -> void:
	var book: Scorer.Rulebook = Game.rulebook()
	var good := Arrangement.new(_level())
	Demos.place(good, Game.crate, Demos.GOOD)
	_eq(good.placements.size(), Demos.GOOD.size(), "好的示例全部放上了")
	var r: Scorer.Result = Scorer.evaluate(_level(), good.placements, book, 1)
	_eq(r.rules(-1), 0, "好的示例不扣分")
	for s: Scorer.SegmentResult in r.segments:
		_check(s.met, "好的示例：第 %d 段的要求达成" % s.slot)
	_check(r.total >= Game.level.target, "好的示例过通关线（%d / %d）" % [r.total, Game.level.target])
	var ids: PackedStringArray = _all_hit_ids(r)
	for id: String in ["clean_open", "build_rise", "detonate", "transition", "lock_in", "flow", "pad_outro", "fade_out"]:
		_check(ids.has(id), "好的示例算到 %s" % id)
	var bad := Arrangement.new(_level())
	Demos.place(bad, Game.crate, Demos.BAD)
	_eq(bad.placements.size(), Demos.BAD.size(), "会扣分的示例全部放上了")
	r = Scorer.evaluate(_level(), bad.placements, book, 1)
	ids = _all_hit_ids(r)
	for id: String in ["drum_clash", "bass_clash", "hard_cut", "dead_air", "riser_miss", "early_lead", "busy_open", "drop_no_drum", "drop_no_bass"]:
		_check(ids.has(id), "会扣分的示例算到 %s" % id)
	_check(not r.segments[2].met, "会扣分的示例：高潮的要求没达成")
	_check(r.total < Game.level.target, "会扣分的示例过不了通关线（%d）" % r.total)


func _all_hit_ids(r: Scorer.Result) -> PackedStringArray:
	var ids: PackedStringArray = []
	for s: Scorer.SegmentResult in r.segments:
		for h: Scorer.RuleHit in s.all_hits():
			ids.append(String(h.rule.id))
	return ids


# ---------------------------------------------------------------- 拼声音

func _test_mixdown() -> void:
	var level: LevelData = _level()
	var placements: Array[Placement] = [_p("four_floor", 0, 1), _p("riser", 2, 2)]
	var stream: AudioStreamSynchronized = Mixdown.build(level, placements)
	_check(stream != null, "拼出了声音")
	_eq(stream.stream_count, 4, "只有用到的两轨，每轨一条本体、一条尾巴")
	var n: int = Mixdown.bar_bytes(_clip("four_floor").audio, level.bpm)
	_eq(n, 88200 * 4, "120 BPM 一小节 88200 个采样（立体声 16 位，一个采样 4 字节）")
	var drums: AudioStreamWAV = stream.get_sync_stream(0)
	var drum_tail: AudioStreamWAV = stream.get_sync_stream(1)
	var end: int = int(n * Mixdown.TAIL_BARS)
	_eq(drums.data.size(), n * level.bars + end, "一轨的长度：16 小节 + 半小节")
	_eq(drum_tail.data.size(), drums.data.size(), "尾巴那条一样长")
	_check(drums.stereo and drum_tail.stereo, "拼出来是立体声")
	var src: PackedByteArray = _clip("four_floor").audio.data
	# 第 5 小节（下标 4，第 2 段的第 1 小节）放的是 Loop 的第 1 小节（4 % 4）
	_check(drums.data.slice(4 * n, 5 * n) == src.slice(0, n), "跟着小节走：第 5 小节放 Loop 的第 1 小节")
	_check(drums.data.slice(6 * n, 7 * n) == src.slice(2 * n, 3 * n), "第 7 小节放 Loop 的第 3 小节")
	var silent := PackedByteArray()
	silent.resize(n)
	_check(drums.data.slice(0, n) == silent, "没放东西的小节是静音")
	_check(drums.data.slice(8 * n, 9 * n) == silent, "这一段放完本体就停")
	_check(drum_tail.data.slice(8 * n, 9 * n) == src.slice(4 * n, 5 * n), "尾巴叠在下一段的第 1 小节上")
	var four_silent := PackedByteArray()
	four_silent.resize(4 * n)
	_check(drum_tail.data.slice(4 * n, 8 * n) == four_silent, "Clip 自己那一段没有尾巴")
	var fx: AudioStreamWAV = stream.get_sync_stream(2)
	var fx_tail: AudioStreamWAV = stream.get_sync_stream(3)
	var riser_src: PackedByteArray = _clip("riser").audio.data
	_check(fx.data.slice(8 * n, 9 * n) == riser_src.slice(0, n), "效果类从 Clip 开头放起")
	_check(fx.data.slice(11 * n, 12 * n) == riser_src.slice(3 * n, 4 * n), "效果类第 4 小节接着放")
	_check(fx_tail.data.slice(12 * n, 13 * n) == riser_src.slice(4 * n, 5 * n), "效果类的尾巴也叠在下一段上")
	# 最后一段的尾巴：放在最后那半小节里
	var last: Array[Placement] = [_p("warm_pad", 1, level.slots() - 1)]
	var at_end: AudioStreamSynchronized = Mixdown.build(level, last)
	_eq(at_end.stream_count, 2, "放在最后一段：一条本体、一条尾巴")
	var pad_src: PackedByteArray = _clip("warm_pad").audio.data
	var pad_tail: AudioStreamWAV = at_end.get_sync_stream(1)
	_check(pad_tail.data.slice(level.bars * n, level.bars * n + end) == pad_src.slice(4 * n, 4 * n + end), "最后一段的尾巴放在最后的半小节里")
	# 尾巴接着本体的最后一个采样（铺底是连着的长音：两边差得少就不会“咔”一声）
	var jump: int = absi(pad_src.decode_s16(4 * n) - pad_src.decode_s16(4 * n - 4))
	_check(jump < 1500, "尾巴和本体接得上（第一个采样只差 %d）" % jump)
	var none: Array[Placement] = []
	_check(Mixdown.build(level, none) == null, "什么都没放：没有声音")


# ---------------------------------------------------------------- 波形

func _test_waveform() -> void:
	var peaks: PackedFloat32Array = Waveform.bar_peaks(_clip("four_floor"), 0, 32, LevelData.BPM)
	_eq(peaks.size(), 32, "一小节 32 栏")
	var top: float = 0.0
	var low: float = 1.0
	for v: float in peaks:
		top = maxf(top, v)
		low = minf(low, v)
	_check(top > 0.6 and top <= 1.0, "鼓的波形有高峰（%.2f）" % top)
	_check(low >= 0.0, "波形不小于 0")
	_check(Waveform.bar_peaks(_clip("four_floor"), 0, 32, LevelData.BPM) == peaks, "第二次取的是存着的")
