class_name FitPlate
extends PanelContainer
## 牌子：大小一直跟着里面的内容，字变长就变长、变短就变短，不定死长度（全局规则“Plates never have a fixed length”）。
## 给自己摆位置的牌子用（不在容器里的：飘字、提示……）；放在容器里的牌子不用它，容器会按最小尺寸排。
## keep：内容变了以后哪一边不动（左边 / 中间 / 右边）；上边一直不动。
## 场景里的 grow_horizontal 要和 keep 对上（左 = End、中 = Both、右 = Begin），运行时设 keep 会顺手把 grow 对上。
## （从 CapitalHero 抄来的同一个做法。）

enum Keep { LEFT, CENTER, RIGHT }

const GROW: Array[GrowDirection] = [GROW_DIRECTION_END, GROW_DIRECTION_BOTH, GROW_DIRECTION_BEGIN]

@export var keep: Keep = Keep.LEFT:
	set(value):
		keep = value
		grow_horizontal = GROW[value]


func _ready() -> void:
	minimum_size_changed.connect(fit)
	fit()


## 缩放到刚好装下内容。脚本换了字以后想马上拿到新大小，可以直接调。
## 用 position / size（不用 get_rect()：那个带着缩放，牌子弹出来缩放的时候会算错）。
func fit() -> void:
	var want: Vector2 = get_combined_minimum_size()
	var x: float = position.x
	if keep == Keep.CENTER:
		x += (size.x - want.x) * 0.5
	elif keep == Keep.RIGHT:
		x += size.x - want.x
	size = want
	position.x = x
