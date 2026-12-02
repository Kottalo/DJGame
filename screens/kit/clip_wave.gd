class_name ClipWave
extends Control
## Clip 里的波形：4 小节，每小节 COLUMNS 栏，按这个 Clip 在 Tracklist 上的位置取声音
## （Loop 跟着小节走：第 b 小节放 Loop 的第 b % 4 小节；一段正好 4 小节，所以放在哪一段都一样）。峰值算一次存着（Waveform）。

const COLUMNS := 26

var clip: ClipData
var start: int = 0
var bpm: int = 140
var color := Color.WHITE


func show_clip(c: ClipData, p_start: int, p_bpm: int, p_color: Color) -> void:
	clip = c
	start = p_start
	bpm = p_bpm
	color = p_color
	queue_redraw()


func _draw() -> void:
	if clip == null or size.x <= 0.0 or size.y <= 0.0:
		return
	var mid: float = size.y * 0.5
	var w: float = size.x / float(COLUMNS * ClipData.BARS)
	for b: int in ClipData.BARS:
		var peaks: PackedFloat32Array = Waveform.bar_peaks(clip, clip.audio_bar(start + b, start), COLUMNS, bpm)
		for i: int in peaks.size():
			var h: float = maxf(1.0, peaks[i] * size.y * 0.94)
			var x: float = (b * COLUMNS + i) * w
			draw_rect(Rect2(x + 0.5, mid - h * 0.5, maxf(1.0, w - 1.0), h), color)
