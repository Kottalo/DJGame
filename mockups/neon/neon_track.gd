extends VBoxContainer
## Tracklist 左边的一个轨道头（霓虹 mockup）：一圈青色的环里写第几轨，下面写“轨道 N”。节点在 neon_track.tscn。


func show_track(index: int) -> void:
	(%Num as Label).text = str(index + 1)
	(%TrackName as Label).text = "轨道 %d" % (index + 1)
