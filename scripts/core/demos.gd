class_name Demos
extends RefCounted
## 调试面板里的两套示例编排（第 1 场、开局的唱片箱）：好的（一路加分、不扣分）和会扣分的（把扣分的规则都踩一遍）。
## 规则测试也拿它们来查（tests/test_runner.gd），估分工具会打出它们的分（tools/level_sim.gd）。
## 一行是 [Clip id, 第几轨, 第几段]（都从 0 数）。

## 前奏：鼓 + 琶音干净开场；铺垫：同节奏型的鼓接上（不硬切），升调蓄力，鼓和贝斯同风格咬合；
## 高潮：升调接冲击引爆，换成碎拍有 FX 过渡；尾声：比高潮少、有铺底，同风格的鼓和贝斯咬合。
const GOOD := [
	[&"four_floor", 0, 0], [&"arp16", 2, 0],
	[&"techno_drum", 0, 1], [&"sub_bass", 1, 1], [&"supersaw", 2, 1], [&"riser", 3, 1],
	[&"amen_break", 0, 2], [&"rolling_bass", 1, 2], [&"pluck", 2, 2], [&"impact", 3, 2],
	[&"halftime", 0, 3], [&"warm_pad", 2, 3], [&"wobble", 3, 3],
]

## 前奏放满、有主音；铺垫两个鼓打架、鼓整套换掉又没有 FX（硬切）；高潮空着（冷场、没鼓没低音、要求没达成）；
## 尾声两个贝斯打架、升调放在最后一段（落空）。
## （滚动贝斯和次低音是特例、叠在一起不算打架，所以尾声叠的是滚动贝斯和摇摆贝斯。）
const BAD := [
	[&"four_floor", 0, 0], [&"sub_bass", 1, 0], [&"pluck", 2, 0], [&"stabs", 3, 0],
	[&"halftime", 0, 1], [&"amen_break", 1, 1], [&"supersaw", 2, 1],
	[&"techno_drum", 0, 3], [&"rolling_bass", 1, 3], [&"wobble", 2, 3], [&"riser", 3, 3],
]


## 按 rows 把唱片箱（crate）里的 Clip 摆上去（先清空；同一种 Clip 找还没用的那张）。
static func place(arrangement: Arrangement, crate: Array[ClipData], rows: Array) -> void:
	arrangement.clear()
	for row: Array in rows:
		for i: int in crate.size():
			if crate[i].id == row[0] and arrangement.card_uses(i) == 0:
				arrangement.place(crate[i], row[1], row[2], i)
				break
