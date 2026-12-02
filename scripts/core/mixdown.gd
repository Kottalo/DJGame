class_name Mixdown
extends RefCounted
## 把编排拼成演出的声音：每一轨按小节把 Clip 的声音（16 位 PCM 的字节）接起来，几轨放进 AudioStreamSynchronized 一起放。
## 只接字节、不逐个采样地算，按“演奏”时现拼也很快。
## Clip 的声音（tools/render_clips.py 做的）：16 位 PCM（不压缩）、立体声、和关卡同一个 BPM，
## ClipData.BARS（4）小节的本体 + 1 小节的尾巴（混响、回声、释音，1 秒内淡到 0）。
## 每一轨拼两条流：本体一条；尾巴另一条，放在这张 Clip 后面那一小节、叠在下一段的开头上。
## 本体从静音开始、尾巴接着本体的最后一个采样，所以同一张 Clip 连着放和一口气渲染的一样，换成别的或者空着也不会爆音。

## 最后再接半小节：最后一小节结算的那一刻声音还在放，尾巴在这半小节里淡完。
const TAIL_BARS := 0.5


## 一小节有几个字节（bpm 下）。
static func bar_bytes(stream: AudioStreamWAV, bpm: int) -> int:
	var frames: int = roundi(stream.mix_rate * 240.0 / bpm)
	return frames * _frame_bytes(stream)


## 能不能拿来拼（16 位 PCM）。
static func usable(stream: AudioStreamWAV) -> bool:
	return stream != null and stream.format == AudioStreamWAV.FORMAT_16_BITS


## 拼好的声音：每一轨一条本体的流，有尾巴的再跟一条尾巴的流（按轨道的顺序：第 1 轨本体、第 1 轨尾巴、第 2 轨本体……）。
## 所有轨都是空的返回 null。
static func build(level: LevelData, placements: Array[Placement]) -> AudioStreamSynchronized:
	var reference: AudioStreamWAV = null
	for p: Placement in placements:
		if usable(p.clip.audio):
			reference = p.clip.audio
			break
	if reference == null:
		return null
	var n: int = bar_bytes(reference, level.bpm)
	var silence := PackedByteArray()
	silence.resize(n)
	var end_bytes: int = int(n * TAIL_BARS) - int(n * TAIL_BARS) % _frame_bytes(reference)
	var end_silence := PackedByteArray()
	end_silence.resize(end_bytes)
	var streams: Array[AudioStreamWAV] = []
	for track: int in level.tracks:
		var body := PackedByteArray()
		var tails := PackedByteArray()
		var any: bool = false
		var any_tail: bool = false
		for bar: int in level.bars:
			var p: Placement = _at(placements, track, bar)
			if p == null or not usable(p.clip.audio):
				if p and not usable(p.clip.audio):
					push_warning("[Mixdown] %s 的声音不是 16 位 PCM，放成静音" % p.clip.id)
				body.append_array(silence)
			else:
				any = true
				body.append_array(segment(p.clip, p.clip.audio_bar(bar, p.start), n))
			var t: PackedByteArray = _tail_before(placements, track, bar, n)
			any_tail = any_tail or not t.is_empty()
			tails.append_array(silence if t.is_empty() else t)
		if not any:
			continue
		body.append_array(end_silence)
		var last: PackedByteArray = _tail_before(placements, track, level.bars, n)
		any_tail = any_tail or not last.is_empty()
		tails.append_array(end_silence if last.is_empty() else last.slice(0, end_bytes))
		streams.append(_wav(reference, body))
		if any_tail:
			streams.append(_wav(reference, tails))
	var sync := AudioStreamSynchronized.new()
	sync.stream_count = streams.size()
	for i: int in streams.size():
		sync.set_sync_stream(i, streams[i])
		sync.set_sync_stream_volume(i, 0.0)
	return sync


## Clip 的声音里第 audio_bar 小节（本体按 4 小节绕回去，不碰后面的尾巴）。n 是一小节几个字节。
static func segment(clip: ClipData, audio_bar: int, n: int) -> PackedByteArray:
	var src: PackedByteArray = clip.audio.data
	var i: int = posmod(audio_bar, body_bars(clip.audio, n))
	var out: PackedByteArray = src.slice(i * n, (i + 1) * n)
	if out.size() < n:
		out.resize(n)
	return out


## 本体有几小节（ClipData.BARS；声音比这短就按它自己的长度）。
static func body_bars(stream: AudioStreamWAV, n: int) -> int:
	return clampi(stream.data.size() / n, 1, ClipData.BARS)


## Clip 的尾巴（本体后面那一小节）；没有尾巴返回空的。
static func tail(clip: ClipData, n: int) -> PackedByteArray:
	var src: PackedByteArray = clip.audio.data
	if src.size() < (ClipData.BARS + 1) * n:
		return PackedByteArray()
	return src.slice(ClipData.BARS * n, (ClipData.BARS + 1) * n)


static func _at(placements: Array[Placement], track: int, bar: int) -> Placement:
	for p: Placement in placements:
		if p.track == track and p.covers(bar):
			return p
	return null


## 这一轨上正好在 bar 之前放完的 Clip 的尾巴（没有就是空的）。
static func _tail_before(placements: Array[Placement], track: int, bar: int, n: int) -> PackedByteArray:
	for p: Placement in placements:
		if p.track == track and p.end() == bar and usable(p.clip.audio):
			return tail(p.clip, n)
	return PackedByteArray()


static func _wav(reference: AudioStreamWAV, data: PackedByteArray) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = reference.mix_rate
	wav.stereo = reference.stereo
	wav.data = data
	return wav


static func _frame_bytes(stream: AudioStreamWAV) -> int:
	var sample: int = 2 if stream.format == AudioStreamWAV.FORMAT_16_BITS else 1
	return sample * (2 if stream.stereo else 1)
