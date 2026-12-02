class_name TrackHead
extends VBoxContainer
## Tracklist 左边的一轨（霓虹）：一个发光的圆圈写轨道号，下面写“轨道 1”。节点在 track_head.tscn（高度和一格一样）。
## 演奏时这一轨在响，圆圈里的灯（%Led）跟着拍子按音部的颜色亮一下、圆圈鼓一下。

var _tween: Tween


func show_track(i: int) -> void:
	(%Num as Label).text = str(i + 1)
	(%TrackName as Label).text = "轨道 %d" % (i + 1)
	(%Led as Control).modulate.a = 0.0


## 跟着拍子亮一下：strength 1 是整个亮成 color，慢慢暗回去。
func blink(color: Color, strength: float) -> void:
	var led: Control = %Led
	var ring: Control = %Ring
	if _tween:
		_tween.kill()
	led.self_modulate = color
	led.modulate.a = clampf(strength, 0.0, 1.0)
	ring.pivot_offset = ring.size * 0.5
	ring.scale = Vector2.ONE * (1.0 + 0.12 * strength)
	_tween = create_tween().set_parallel()
	_tween.tween_property(led, "modulate:a", 0.0, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_property(ring, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func lit() -> float:
	return (%Led as Control).modulate.a


func reset() -> void:
	if _tween:
		_tween.kill()
	(%Led as Control).modulate.a = 0.0
	(%Ring as Control).scale = Vector2.ONE
