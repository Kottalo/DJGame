class_name ClipWave
extends Control
## Clip 里的波形：每小节 COLUMNS 栏，按这个 Clip 在轨道上的位置取声音
## （Loop 跟着小节走：第 b 小节放 Loop 的第 b % 4 小节，所以挪了位置波形跟着变）。峰值算一次存着（Waveform）。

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
	var w: float = size.x / float(COLUMNS * clip.bars)
	for b: int in clip.bars:
		var peaks: PackedFloat32Array = Waveform.bar_peaks(clip, clip.audio_bar(start + b, start), COLUMNS, bpm)
		for i: int in peaks.size():
			var h: float = maxf(1.0, peaks[i] * size.y * 0.94)
			var x: float = (b * COLUMNS + i) * w
			draw_rect(Rect2(x + 0.5, mid - h * 0.5, maxf(1.0, w - 1.0), h), color)
