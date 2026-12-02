extends Control
## 图标候选的预览（挑图标用，不是游戏画面）：每个音部一行，每个候选一格：放大的图标 + 放进真的 Clip 卡片里的样子。
## 候选是从 Flaticon 找来的黑色单色图标，只当形状的参考：用户挑定以后，再让 SpriteCook 照着生成正式的图标
## （用户的规矩：图标不自己画，去 Flaticon 找来给用户挑）。图片不进仓库。
## 清单是一个 JSON，命令行带 "-- --icons <清单.json>"：
##   {"title": "标题", "note": "标题旁边的说明（可以不写）", "rows": [{"part": "drum", "items": [{"label": "A", "file": "绝对路径.png"}]}]}
## 出图：python -I tools/offscreen.py GODOT -- --path . res://mockups/icon_picker.tscn -- --icons <清单.json> --shot shots/icons.png

const ROW := preload("res://mockups/neon/icon_row.tscn")
const LOOK := preload("res://mockups/neon/neon_look.tres")


func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var at: int = args.find("--icons")
	if at < 0 or at + 1 >= args.size():
		return
	show_manifest(args[at + 1])


func show_manifest(path: String) -> void:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary:
		push_error("[图标候选] 读不了清单：%s" % path)
		return
	var look: NeonLook = LOOK.duplicate() as NeonLook
	(%Title as Label).text = str((data as Dictionary).get("title", "图标候选"))
	if (data as Dictionary).has("note"):
		(%Note as Label).text = str((data as Dictionary)["note"])
	for row_data: Dictionary in (data as Dictionary).get("rows", []):
		var row: Node = ROW.instantiate()
		%Rows.add_child(row)
		row.show_row(row_data, look)


func rows() -> Array[Node]:
	return %Rows.get_children()
