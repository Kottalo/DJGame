class_name Mixdown
extends RefCounted
## 把编排拼成演出的声音：每一轨按小节把 Clip 的声音（16 位 PCM 的字节）接起来，几轨放进 AudioStreamSynchronized 一起放。
## 只接字节、不逐个采样地算，按“演奏”时现拼也很快。
## Clip 的声音要求（tools/gen_audio.py 生成的都是这样）：16 位 PCM（不压缩）、和关卡同一个 BPM；
## 跟着小节走的 Loop 每一小节自成一段（声音不跨小节线），所以任意拼接都不会爆音。

## 最后再接半小节静音：最后一小节结算的那一刻声音还在放。
const TAIL_BARS := 0.5


## 一小节有几个字节（bpm 下）。
static func bar_bytes(stream: AudioStreamWAV, bpm: int) -> int:
	var frames: int = roundi(stream.mix_rate * 240.0 / bpm)
	return frames * _frame_bytes(stream)


## 能不能拿来拼（16 位 PCM）。
static func usable(stream: AudioStreamWAV) -> bool:
	return stream != null and stream.format == AudioStreamWAV.FORMAT_16_BITS


## 拼好的声音（每一轨一个子流）。所有轨都是空的返回 null。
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
	var tail := PackedByteArray()
	tail.resize(int(n * TAIL_BARS) - int(n * TAIL_BARS) % _frame_bytes(reference))
	var streams: Array[AudioStreamWAV] = []
	for track: int in level.tracks:
		var data := PackedByteArray()
		var any: bool = false
		for bar: int in level.bars:
			var p: Placement = _at(placements, track, bar)
			if p == null or not usable(p.clip.audio):
				if p and not usable(p.clip.audio):
					push_warning("[Mixdown] %s 的声音不是 16 位 PCM，放成静音" % p.clip.id)
				data.append_array(silence)
				continue
			any = true
			data.append_array(segment(p.clip, p.clip.audio_bar(bar, p.start), n))
		if not any:
			continue
		data.append_array(tail)
		var wav := AudioStreamWAV.new()
		wav.format = AudioStreamWAV.FORMAT_16_BITS
		wav.mix_rate = reference.mix_rate
		wav.stereo = reference.stereo
		wav.data = data
		streams.append(wav)
	var sync := AudioStreamSynchronized.new()
	sync.stream_count = streams.size()
	for i: int in streams.size():
		sync.set_sync_stream(i, streams[i])
		sync.set_sync_stream_volume(i, 0.0)
	return sync


## Clip 的声音里第 audio_bar 小节（Loop 按自己的长度绕回去）。n 是一小节几个字节。
static func segment(clip: ClipData, audio_bar: int, n: int) -> PackedByteArray:
	var src: PackedByteArray = clip.audio.data
	var loop_bars: int = maxi(1, src.size() / n)
	var i: int = posmod(audio_bar, loop_bars)
	var out: PackedByteArray = src.slice(i * n, (i + 1) * n)
	if out.size() < n:
		out.resize(n)
	return out


static func _at(placements: Array[Placement], track: int, bar: int) -> Placement:
	for p: Placement in placements:
		if p.track == track and p.covers(bar):
			return p
	return null


static func _frame_bytes(stream: AudioStreamWAV) -> int:
	var sample: int = 2 if stream.format == AudioStreamWAV.FORMAT_16_BITS else 1
	return sample * (2 if stream.stereo else 1)
