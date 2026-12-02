class_name Demos
extends RefCounted
## 调试面板里的两套示例编排（第 1 场、开局的唱片箱）：好的（一路加分、不扣分）和会扣分的（把扣分的规则都踩一遍）。
## 规则测试也拿它们来查（tests/test_runner.gd），估分工具会打出它们的分（tools/level_sim.gd）。
## 一行是 [Clip id, 第几轨, 第几段]（都从 0 数）。

## 前奏：只有一个鼓，干净开场；铺垫：没有鼓、比前奏多（蓄力），同一轨 Techno 接 Techno（顺接）；
## 高潮：鼓和贝斯一起进来（引爆），全编制；尾声：换成半拍的鼓、有铺底垫着（过渡），同风格的鼓和贝斯咬合，
## 比高潮少（渐出），同一轨 Trance 接 Trance（顺接）。四踩鼓没用上。
const GOOD := [
	[&"techno_drum", 1, 0],
	[&"sub_bass", 1, 1], [&"supersaw", 2, 1],
	[&"amen_break", 0, 2], [&"rolling_bass", 1, 2], [&"pluck", 2, 2], [&"stabs", 3, 2],
	[&"halftime", 0, 3], [&"warm_pad", 1, 3], [&"wobble", 3, 3],
]

## 前奏放满、有主音和贝斯；铺垫两个鼓打架、鼓整套换掉又没有铺底（硬切）；高潮空着（冷场、没鼓没低音、要求没达成）；
## 尾声两个贝斯打架。
const BAD := [
	[&"four_floor", 0, 0], [&"wobble", 1, 0], [&"pluck", 2, 0], [&"stabs", 3, 0],
	[&"halftime", 0, 1], [&"amen_break", 1, 1], [&"supersaw", 2, 1],
	[&"techno_drum", 0, 3], [&"rolling_bass", 1, 3], [&"sub_bass", 2, 3],
]


## 按 rows 把唱片箱（crate）里的 Clip 摆上去（先清空；同一种 Clip 找还没用的那张）。
static func place(arrangement: Arrangement, crate: Array[ClipData], rows: Array) -> void:
	arrangement.clear()
	for row: Array in rows:
		for i: int in crate.size():
			if crate[i].id == row[0] and arrangement.card_uses(i) == 0:
				arrangement.place(crate[i], row[1], row[2], i)
				break
