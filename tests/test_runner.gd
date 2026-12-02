extends Node
## 规则测试（不开画面）：数据齐不齐、编排（放、挪、拿掉）、结算（基础分、特效、组合、段落要求）、拼声音、波形。
## 用法：Godot --headless --path . res://tests/test_runner.tscn
## 全部通过退出码 0，有失败的退出码 1（失败的一条一条打出来）。

var _passed: int = 0
var _failed: PackedStringArray = []


func _ready() -> void:
	_test_data()
	_test_arrangement()
	_test_scorer()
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


func _level() -> LevelData:
	return load("res://data/levels/level_01.tres")


func _score(placements: Array[Placement], seed: int = 1) -> Scorer.Result:
	return Scorer.evaluate(_level(), placements, Game.combos, seed)


func _p(id: String, track: int, start: int) -> Placement:
	return Placement.new(_clip(id), track, start)


# ---------------------------------------------------------------- 数据

func _test_data() -> void:
	_eq(Game.parts.size(), 8, "音部数")
	_eq(Game.genres.size(), 6, "风格数")
	_eq(Game.combos.size(), 9, "组合数")
	_check(Game.crate.size() >= 10, "开局唱片箱至少 10 张")
	_check(Game.level != null and Game.level.sections.size() == 4, "第 1 场有 4 段")
	var covered: int = 0
	for s: SectionData in Game.level.sections:
		covered += s.bars
	_eq(covered, Game.level.bars, "段落连起来盖满全部小节")
	for c: ClipData in Game.crate:
		_check(Game.parts.has(c.part), "%s 的音部 %s 存在" % [c.id, c.part])
		_check(Game.genres.has(c.genre), "%s 的风格 %s 存在" % [c.id, c.genre])
		_check(c.bars in [1, 2, 4, 8], "%s 的长度是 1/2/4/8" % c.id)
		_check(Mixdown.usable(c.audio), "%s 的声音是 16 位 PCM（导入时没压缩）" % c.id)
		if Mixdown.usable(c.audio):
			var n: int = Mixdown.bar_bytes(c.audio, 140)
			_eq(c.audio.mix_rate, 44100, "%s 的采样率" % c.id)
			_eq(c.audio.data.size() % n, 0, "%s 的声音是整数个小节" % c.id)
			var bars: int = c.audio.data.size() / n
			_eq(bars, c.bars if c.oneshot else 4, "%s 的声音有几小节" % c.id)
		if c.effect != ClipData.Effect.NONE:
			_check(c.describe() != "", "%s 有特效说明" % c.id)
	_eq(_clip("sub_bass").describe(), "同小节每多 1 个 Drum：+1", "次低音的说明")
	_eq(_clip("vocal_chop").describe(), "每小节 33% 机率：这一小节 ×2", "人声切片的说明")
	_eq(_clip("supersaw").describe(), "在高潮段：×2", "超锯齿的说明")
	_eq(Game.level.sections[1].need_text(), "Trance · Lead", "铺垫段的要求")


# ---------------------------------------------------------------- 编排

func _test_arrangement() -> void:
	var a := Arrangement.new(_level())
	var four: ClipData = _clip("four_floor")
	var p: Placement = a.place(four, 0, 0, 3)
	_check(p != null, "空轨道放得下")
	_check(a.place(four, 0, 2) == null, "同一轨重叠放不下")
	_check(a.place(four, 0, 4) != null, "紧挨着放得下")
	_check(a.place(four, 1, 14) == null, "超出最后一小节放不下")
	_check(a.place(four, 5, 0) == null, "没有第 6 轨")
	_eq(a.clamp_start(four, 14), 12, "拖到最后往回靠")
	_eq(a.clamp_start(four, -3), 0, "拖到最前往回靠")
	_check(a.move(p, 1, 2), "挪到别的轨")
	_eq(a.at(1, 3), p, "挪过去以后在那里")
	_check(not a.move(p, 0, 6), "挪到占着的地方不动")
	_eq(p.track, 1, "没挪成还在原来的轨")
	_eq(a.card_uses(3), 1, "第 3 张用了一次")
	var pad: Placement = a.place(_clip("warm_pad"), 2, 0)
	# 第 5 小节（下标 4）：挪过去的四踩鼓（2–5）、第 1 轨的四踩鼓（4–7）、暖铺底（0–7）
	var order: Array[Placement] = a.playing_at(4)
	_eq(order.size(), 3, "第 5 小节响着 3 个")
	if order.size() == 3:
		_check(order[0].track <= order[1].track and order[1].track <= order[2].track, "按轨道排")
	a.remove(pad)
	_eq(a.playing_at(4).size(), 2, "拿掉以后少一个")
	a.clear()
	_check(a.is_empty(), "清空")


# ---------------------------------------------------------------- 结算

func _test_scorer() -> void:
	var empty: Array[Placement] = []
	_eq(_score(empty).total, 0, "空编排 0 分")

	# 只有四踩鼓（2 分 × 4 小节，前奏没有要求）
	var one: Array[Placement] = [_p("four_floor", 0, 0)]
	var r: Scorer.Result = _score(one)
	_eq(r.bars[0].score, 2, "四踩鼓一小节 2 分")
	_eq(r.total, 8, "四踩鼓 4 小节 8 分")

	# 律动：Drum + Bass +50%
	var groove: Array[Placement] = [_p("four_floor", 0, 0), _p("rolling_bass", 1, 0)]
	r = _score(groove)
	_eq(r.bars[0].combo.id, &"groove", "Drum + Bass 是律动")
	_eq(r.bars[0].score, 6, "律动：(2 + 2) × 1.5")

	# 能量爆发：Drum ×2 + Bass + Lead，在高潮段（第 9–12 小节）
	var drop: Array[Placement] = [_p("amen_break", 0, 8), _p("halftime", 1, 8), _p("wobble", 2, 8), _p("supersaw", 3, 8)]
	r = _score(drop)
	var b: Scorer.BarResult = r.bars[8]
	_eq(b.combo.id, &"big_drop", "Drum×2 + Bass + Lead 是能量爆发")
	# 阿门 2+3（有 Bass）、半拍 3、摇摆 3+4（只有它一个 Bass）、超锯齿 2×2（高潮段）= 19，× 3
	_eq(b.base, 19, "能量爆发那一小节的基础分")
	_eq(b.score, 57, "能量爆发：19 × 3")
	var drop_section: Scorer.SectionResult = r.sections[2]
	_check(drop_section.met, "高潮段有 DnB 的 Drum：达成")
	_eq(drop_section.delta, roundi(drop_section.sum * 0.5), "达成 +50%")
	_check(not r.sections[1].met, "铺垫段没有 Trance 的 Lead：没达成")

	# 暖铺底：别的 Clip 各 +1（自己不加）
	var glue: Array[Placement] = [_p("warm_pad", 0, 0), _p("four_floor", 1, 0), _p("rolling_bass", 2, 0)]
	r = _score(glue)
	_eq(r.bars[0].base, 7, "暖铺底：1 + (2+1) + (2+1)")
	_eq(r.bars[0].score, 11, "暖铺底 + 律动：7 × 1.5 四舍五入")

	# 升调：放完的下一小节 ×2
	var riser: Array[Placement] = [_p("riser", 0, 2), _p("four_floor", 1, 4)]
	r = _score(riser)
	_eq(r.bars[4].mult, 2.0, "升调后的那一小节 ×2")
	_eq(r.bars[4].score, 4, "升调：四踩鼓 2 × 2")
	_check(r.bars[4].notes.size() == 1, "升调写进了这一小节的说明")

	# 冲击：从段落第一小节放 +8
	var impact: Array[Placement] = [_p("impact", 0, 4)]
	r = _score(impact)
	_eq(r.bars[4].base, 10, "冲击在段落第一小节：2 + 8")
	var impact_late: Array[Placement] = [_p("impact", 0, 5)]
	_eq(_score(impact_late).bars[5].base, 2, "冲击不在段落第一小节：2")

	# 纯正：三个 Trance，没有音部组合
	var pure: Array[Placement] = [_p("rolling_bass", 0, 4), _p("supersaw", 1, 4), _p("arp16", 2, 4)]
	r = _score(pure)
	_check(r.bars[4].combo == null, "Bass + Lead + Arp 没有音部组合")
	_eq(r.bars[4].genre_combo.id, &"pure", "三个 Trance 是纯正")
	_eq(r.bars[4].score, 9, "纯正：6 × 1.5")
	_check(r.sections[1].met, "铺垫段有 Trance 的 Lead：达成")

	# 没达成扣分：铺垫段只有四踩鼓
	var fail: Array[Placement] = [_p("four_floor", 0, 4)]
	r = _score(fail)
	_eq(r.sections[1].delta, -4, "铺垫段没达成：8 分扣一半")
	_eq(r.total, 4, "总分算上扣的")
	_eq(r.total_until(6), 6, "演到第 7 小节：段落还没结束，不扣")
	_eq(r.total_until(7), 4, "演完铺垫段：扣了")

	# 机率：100% 一定翻倍、0% 一定不翻
	var sure: ClipData = _clip("vocal_chop").duplicate()
	sure.chance = 1.0
	var never: ClipData = _clip("vocal_chop").duplicate()
	never.chance = 0.0
	var a: Array[Placement] = [Placement.new(sure, 0, 0)]
	var c: Array[Placement] = [Placement.new(never, 0, 0)]
	_eq(_score(a).bars[0].score, 6, "100% 机率：3 × 2")
	_eq(_score(c).bars[0].score, 3, "0% 机率：3")
	var chance: Array[Placement] = [_p("vocal_chop", 0, 0), _p("vocal_chop", 0, 1), _p("vocal_chop", 0, 2), _p("vocal_chop", 0, 3)]
	_eq(_score(chance, 7).total, _score(chance, 7).total, "同一个 seed 结果一样")

	# 每多一个 Drum +1（次低音）
	var sub: Array[Placement] = [_p("sub_bass", 0, 0), _p("four_floor", 1, 0), _p("amen_break", 2, 0)]
	r = _score(sub)
	_eq(r.bars[0].clips[0].value, 3, "次低音：1 + 2 个 Drum")

	# 预览用的组合查询和结算一样
	var active: Array[Placement] = [_p("four_floor", 0, 0), _p("rolling_bass", 1, 0), _p("stabs", 2, 0), _p("pluck", 3, 0)]
	var found: Array[ComboData] = Scorer.combos_at(active, Game.combos)
	_eq(found[0].id, &"full_band", "Drum + Bass + Chord + Lead 是全编制")


# ---------------------------------------------------------------- 拼声音

func _test_mixdown() -> void:
	var level: LevelData = _level()
	var placements: Array[Placement] = [_p("four_floor", 0, 1), _p("riser", 2, 6)]
	var stream: AudioStreamSynchronized = Mixdown.build(level, placements)
	_check(stream != null, "拼出了声音")
	_eq(stream.stream_count, 2, "只有用到的两轨")
	var n: int = Mixdown.bar_bytes(_clip("four_floor").audio, level.bpm)
	_eq(n, 75600 * 2, "140 BPM 一小节 75600 个采样")
	var drums: AudioStreamWAV = stream.get_sync_stream(0)
	var tail: int = int(n * Mixdown.TAIL_BARS)
	_eq(drums.data.size(), n * level.bars + tail, "一轨的长度：16 小节 + 半小节")
	var src: PackedByteArray = _clip("four_floor").audio.data
	# 第 2 小节（下标 1）放的是 Loop 的第 2 小节（下标 1）
	_check(drums.data.slice(n, 2 * n) == src.slice(n, 2 * n), "跟着小节走：第 2 小节放 Loop 的第 2 小节")
	_check(drums.data.slice(4 * n, 5 * n) == src.slice(0, n), "第 5 小节绕回 Loop 的第 1 小节")
	var silent := PackedByteArray()
	silent.resize(n)
	_check(drums.data.slice(0, n) == silent, "没放东西的小节是静音")
	var fx: AudioStreamWAV = stream.get_sync_stream(1)
	var riser_src: PackedByteArray = _clip("riser").audio.data
	_check(fx.data.slice(6 * n, 7 * n) == riser_src.slice(0, n), "效果类从 Clip 开头放起")
	_check(fx.data.slice(7 * n, 8 * n) == riser_src.slice(n, 2 * n), "效果类第二小节接着放")
	var none: Array[Placement] = []
	_check(Mixdown.build(level, none) == null, "什么都没放：没有声音")


# ---------------------------------------------------------------- 波形

func _test_waveform() -> void:
	var peaks: PackedFloat32Array = Waveform.bar_peaks(_clip("four_floor"), 0, 32, 140)
	_eq(peaks.size(), 32, "一小节 32 栏")
	var top: float = 0.0
	var low: float = 1.0
	for v: float in peaks:
		top = maxf(top, v)
		low = minf(low, v)
	_check(top > 0.6 and top <= 1.0, "鼓的波形有高峰（%.2f）" % top)
	_check(low >= 0.0, "波形不小于 0")
	_check(Waveform.bar_peaks(_clip("four_floor"), 0, 32, 140) == peaks, "第二次取的是存着的")
