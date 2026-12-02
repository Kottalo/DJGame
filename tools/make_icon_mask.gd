extends SceneTree
## 把一张单色图标（黑的白的都行、透明底，比如 Flaticon 的黑色图标）做成游戏用的图标：白色、只留透明度，
## 最大边缩到 256（游戏里图标最大 64 px 左右，留余量给高分屏），存成 PNG。游戏里用 modulate 上色。
##   GODOT --headless -s res://tools/make_icon_mask.gd -- <输入.png> <输出.png>
## 输出放进项目以后，它的 .import 要开 mipmaps（缩小显示不发虚、不闪）。

const MAX_SIZE := 256


func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() < 2:
		push_error("用法：-- <输入.png> <输出.png>")
		quit(1)
		return
	var image := Image.load_from_file(args[0])
	if image == null:
		push_error("读不了：%s" % args[0])
		quit(1)
		return
	image.convert(Image.FORMAT_LA8)
	var longest: int = maxi(image.get_width(), image.get_height())
	if longest > MAX_SIZE:
		var k: float = float(MAX_SIZE) / longest
		image.resize(roundi(image.get_width() * k), roundi(image.get_height() * k), Image.INTERPOLATE_LANCZOS)
	var bytes: PackedByteArray = image.get_data()
	for i: int in range(0, bytes.size(), 2):
		bytes[i] = 255
	var mask := Image.create_from_data(image.get_width(), image.get_height(), false, Image.FORMAT_LA8, bytes)
	mask.convert(Image.FORMAT_RGBA8)
	var err: Error = mask.save_png(args[1])
	print("[图标] %s %s（%s）" % [args[1], mask.get_size(), error_string(err)])
	quit(0 if err == OK else 1)
