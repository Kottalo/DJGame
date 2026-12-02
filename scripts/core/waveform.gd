class_name Waveform
extends RefCounted
## Clip 的波形（轨道上的 Clip 里画的那条）：一小节分成几栏，每栏取最大的振幅，按这段声音最响的地方归一到 0–1。
## 算一次存着（同一个声音、同一小节、同样栏数只算一次）。隔几个采样取一个，够画图用。

const STRIDE := 12

static var _cache: Dictionary = {}
static var _loudest: Dictionary = {}


## clip 的声音第 audio_bar 小节（Loop 会绕回去）的 columns 栏波形。
static func bar_peaks(clip: ClipData, audio_bar: int, columns: int, bpm: int) -> PackedFloat32Array:
	var stream: AudioStreamWAV = clip.audio
	if not Mixdown.usable(stream):
		return PackedFloat32Array()
	var n: int = Mixdown.bar_bytes(stream, bpm)
	var data: PackedByteArray = stream.data
	var loop_bars: int = maxi(1, data.size() / n)
	var i: int = posmod(audio_bar, loop_bars)
	var key: String = "%s|%d|%d|%d" % [stream.resource_path, i, columns, bpm]
	if _cache.has(key):
		return _cache[key]
	var top: float = _peak(stream)
	var out := PackedFloat32Array()
	out.resize(columns)
	var frame: int = 4 if stream.stereo else 2
	var frames: int = n / frame
	for col: int in columns:
		var from: int = i * n + int(float(col) / columns * frames) * frame
		var to: int = i * n + int(float(col + 1) / columns * frames) * frame
		var m: int = 0
		var at: int = from
		while at < to and at + 1 < data.size():
			m = maxi(m, absi(data.decode_s16(at)))
			at += frame * STRIDE
		out[col] = clampf(m / top, 0.0, 1.0)
	_cache[key] = out
	return out


## 整段声音最响的地方（取样同上）。
static func _peak(stream: AudioStreamWAV) -> float:
	var key: String = stream.resource_path
	if _loudest.has(key):
		return _loudest[key]
	var data: PackedByteArray = stream.data
	var frame: int = 4 if stream.stereo else 2
	var m: int = 1
	var at: int = 0
	while at + 1 < data.size():
		m = maxi(m, absi(data.decode_s16(at)))
		at += frame * STRIDE
	_loudest[key] = float(m)
	return float(m)
