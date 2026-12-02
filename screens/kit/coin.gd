class_name Coin
extends Panel
## 一枚金币（主题里的 Coin，圆的）：一小节放完时从轨道上的 Clip 飞到分数条的实心那一截的头上，到了就缩掉。节点在 coin.tscn。


## 从 from 飞到 to（父节点的坐标），先停 delay 秒，路线往上拱一点。飞完自己删掉。
func fly(from: Vector2, to: Vector2, delay: float = 0.0, time: float = 0.45) -> void:
	pivot_offset = size / 2.0
	position = from - size / 2.0
	scale = Vector2.ONE * 0.4
	modulate.a = 0.0
	var arc: Vector2 = from.lerp(to, 0.5) + Vector2(0.0, -minf(140.0, from.distance_to(to) * 0.35))
	# 二次贝塞尔：from → arc → to
	var along := func(k: float) -> void:
		position = from.lerp(arc, k).lerp(arc.lerp(to, k), k) - size / 2.0
	var t: Tween = create_tween()
	t.tween_interval(delay)
	t.tween_property(self, "modulate:a", 1.0, 0.06)
	t.parallel().tween_property(self, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_method(along, 0.0, 1.0, time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	t.tween_property(self, "scale", Vector2.ONE * 0.2, 0.08)
	t.tween_callback(queue_free)
