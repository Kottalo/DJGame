class_name GigClock
extends Node
## 演奏的进度（编排画面里的 GigClock 节点）：按“演奏”时用 Scorer 一次把分算好、用 Mixdown 拼好声音放出来，
## 然后跟着进度一拍一拍、一小节一小节、一段一段地发信号，画面照着放结算的演出。
## - 时间以声音的播放位置为准（加上上次混音以来的时间、减去声卡的延迟）；只往前走，差得少就慢慢靠过去。
##   声音没在走（无窗口自测的假声卡）就按帧的时间走。
## - 调试的演奏速度：Engine.time_scale 让帧的时间变快，声音的 pitch_scale 跟着变快（set_speed）。
## - 同一个时刻的先后：上一小节结算（bar_done）→ 上一段放完（segment_done）→ 下一段开始（segment_started）→ 下一拍（beat）。

## 第 index 拍开始（0 起；index / 4 是第几小节）。
signal beat(index: int)
## 第 bar 小节放完了（seg：它在的那一段的结算）。
signal bar_done(bar: int, seg: Scorer.SegmentResult)
## 一段开始（“接”的规则这时候结算）。
signal segment_started(seg: Scorer.SegmentResult)
## 一段放完（在这一段最后一小节的 bar_done 之后；组合、“叠”“位置”的规则、段落要求这时候结算）。
signal segment_done(seg: Scorer.SegmentResult)
## 放完了（最后一小节之后再等半小节，声音的尾巴）。
signal finished

const BEATS_PER_BAR := 4
## 声音和帧的时间差多少以内慢慢靠过去（再多就直接跳到声音的位置，只往前跳）。
const SNAP := 0.25

@export var player: AudioStreamPlayer

var level: LevelData
var result: Scorer.Result
## 演到第几秒（第 1 小节的开头是 0）。
var time: float = 0.0
var running: bool = false

var _next_beat: int = 0
var _next_bar: int = 0
var _next_seg: int = 0
var _last_audio: float = -1.0
var _audio_moving: bool = false


func start(p_level: LevelData, placements: Array[Placement], book: Scorer.Rulebook, seed: int) -> void:
	level = p_level
	result = Scorer.evaluate(level, placements, book, seed)
	time = 0.0
	_next_beat = 0
	_next_bar = 0
	_next_seg = 0
	_last_audio = -1.0
	_audio_moving = false
	player.stream = Mixdown.build(level, placements)
	player.pitch_scale = Game.speed
	if player.stream:
		player.play()
	running = true


func stop() -> void:
	running = false
	player.stop()
	player.stream = null


func set_speed(speed: float) -> void:
	player.pitch_scale = speed


## 演到第几小节（带小数：1.5 是第 2 小节的一半）。
func bar_position() -> float:
	return time / level.bar_seconds() if level else 0.0


func _process(delta: float) -> void:
	if not running:
		return
	var target: float = time + delta
	var heard: float = _audio_time()
	if heard >= 0.0:
		target = heard if absf(heard - target) > SNAP else lerpf(target, heard, 0.2)
	time = maxf(time, target)
	var bar_sec: float = level.bar_seconds()
	var beats: int = level.bars * BEATS_PER_BAR
	var slots: int = level.slots()
	while running:
		var bar_at: float = (_next_bar + 1) * bar_sec if _next_bar < level.bars else INF
		var seg_at: float = (_next_seg * ClipData.BARS) * bar_sec if _next_seg < slots else INF
		var beat_at: float = _beat_time(_next_beat, bar_sec) if _next_beat < beats else INF
		if bar_at <= time and bar_at <= seg_at and bar_at <= beat_at:
			_finish_bar(_next_bar)
			_next_bar += 1
		elif seg_at <= time and seg_at <= beat_at:
			segment_started.emit(result.segments[_next_seg])
			_next_seg += 1
		elif beat_at <= time:
			beat.emit(_next_beat)
			_next_beat += 1
		else:
			break
	if running and _next_bar >= level.bars and time >= (level.bars + Mixdown.TAIL_BARS) * bar_sec:
		running = false
		finished.emit()


## 第 index 拍从第几秒起（按“第几小节 + 小节里第几拍”算：每小节的第一拍和小节线的时间一模一样，先后不会乱）。
func _beat_time(index: int, bar_sec: float) -> float:
	@warning_ignore("integer_division")
	var bar: int = index / BEATS_PER_BAR
	return bar * bar_sec + (index % BEATS_PER_BAR) * (bar_sec / BEATS_PER_BAR)


func _finish_bar(bar: int) -> void:
	@warning_ignore("integer_division")
	var seg: Scorer.SegmentResult = result.segments[bar / ClipData.BARS]
	bar_done.emit(bar, seg)
	if running and (bar + 1) % ClipData.BARS == 0:
		segment_done.emit(seg)


## 声音放到第几秒；声音没在走返回 -1。
func _audio_time() -> float:
	if player.stream == null or not player.playing:
		return -1.0
	var pos: float = player.get_playback_position()
	if not _audio_moving:
		if _last_audio >= 0.0 and not is_equal_approx(pos, _last_audio):
			_audio_moving = true
		_last_audio = pos
		if not _audio_moving:
			return -1.0
	var ahead: float = (AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency()) * player.pitch_scale
	return maxf(0.0, pos + ahead)
