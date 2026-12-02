class_name TrackHead
extends MarginContainer
## 编排区左边的一轨：名字、这一轨上有什么（编排时写几个 Clip，演奏时写正在响的那个）；
## 演奏时这一轨在响，左边的灯跟着拍子按音部的颜色闪。节点在 track_head.tscn（上下留的空和轨道上的 Clip 对齐）。

## 灯不亮时的颜色。
@export var idle_color := Color(0.2, 0.215, 0.27)

var _tween: Tween


func show_track(i: int) -> void:
	(%Name as Label).text = "Track %d" % (i + 1)
	(%Led as Control).self_modulate = idle_color


func show_summary(text: String) -> void:
	(%Sub as Label).text = text


## 跟着拍子亮一下：strength 1 是整个亮成 color，慢慢暗回去。
func blink(color: Color, strength: float) -> void:
	var led: Control = %Led
	if _tween:
		_tween.kill()
	led.self_modulate = idle_color.lerp(color, clampf(strength, 0.0, 1.0))
	_tween = create_tween()
	_tween.tween_property(led, "self_modulate", idle_color, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func reset() -> void:
	if _tween:
		_tween.kill()
	(%Led as Control).self_modulate = idle_color
