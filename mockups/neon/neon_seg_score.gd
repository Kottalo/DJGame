extends HBoxContainer
## Tracklist 一段下面的“段得分”（霓虹 mockup）：黄色小字 + 一个圆章写分数。节点在 neon_seg_score.tscn。
## 分数那个 Label 宽度固定（放得下三位数），分数变了旁边不动。


func show_score(points: int) -> void:
	(%Number as Label).text = str(points)
