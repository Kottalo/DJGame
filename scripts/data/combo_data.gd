class_name ComboData
extends Resource
## 组合：同一小节里同时响着的 Clip，按音部数个数，够了就有加成（像扑克的牌型）。一个组合一个 .tres，在 data/combos/。
## 音部组合一小节只算最好的一个（加成最高的）；“同风格”组合另外叠加上去。

enum Kind {
	PARTS,       ## 按音部数：needs 里每个音部都够数
	SAME_GENRE,  ## 至少 min_clips 个 Clip，而且全是同一种风格
}

@export var id: StringName
@export var title: String
@export var kind: Kind = Kind.PARTS
## PARTS：音部 id → 至少几个。
@export var needs: Dictionary[StringName, int] = {}
## SAME_GENRE：至少几个 Clip。
@export var min_clips: int = 3
## 加成（百分比）。
@export var bonus: int = 50
## 组合表里的顺序。
@export var order: int = 0


## part_counts：音部 id → 这一小节里有几个；genre_counts：风格 id → 几个；count：一共几个 Clip。
func matches(part_counts: Dictionary, genre_counts: Dictionary, count: int) -> bool:
	if kind == Kind.SAME_GENRE:
		return count >= min_clips and genre_counts.size() == 1
	if needs.is_empty():
		return false
	for part: StringName in needs:
		if int(part_counts.get(part, 0)) < needs[part]:
			return false
	return true
