extends RefCounted
## 无窗口自测共用的小工具（只在 debug 版里有）。（从 CapitalHero 的同名文件改的。）

const SCREEN := Rect2(0, 0, 1920, 1080)


static func rect(c: Control) -> String:
	var r: Rect2 = c.get_global_rect()
	return "(%d,%d %dx%d)" % [r.position.x, r.position.y, r.size.x, r.size.y]


## 子树里看得见、不换行的 Label / Button，字比框宽的列出来（截掉的也算：说明放不下）。
static func overflow(root: Node) -> String:
	var out: PackedStringArray = []
	for node: Node in all_nodes(root):
		var c: Control = node as Control
		if c == null or not c.is_visible_in_tree():
			continue
		var text: String = ""
		if c is Label and (c as Label).autowrap_mode == TextServer.AUTOWRAP_OFF:
			text = (c as Label).text
		elif c is Button and (c as Button).autowrap_mode == TextServer.AUTOWRAP_OFF:
			text = (c as Button).text
		if text == "" or text.contains("\n"):
			continue
		var font: Font = c.get_theme_font("font")
		var w: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, c.get_theme_font_size("font_size")).x
		var room: float = c.size.x
		if c is Button:
			var box: StyleBox = c.get_theme_stylebox("normal")
			room -= box.get_content_margin(SIDE_LEFT) + box.get_content_margin(SIDE_RIGHT)
		if w > room + 0.5:
			out.append("%s「%s」%d > %d" % [c.name, text, int(w), int(room)])
	return "没有" if out.is_empty() else "，".join(out)


## 子树里看得见、接鼠标的控件，超出 1920×1080 的列出来（滚动框里的不算：滚动框会裁掉）。
static func off_screen(root: Node) -> String:
	var out: PackedStringArray = []
	for node: Node in all_nodes(root):
		var c: Control = node as Control
		if c == null or not c.is_visible_in_tree() or in_scroll(c):
			continue
		if not SCREEN.grow(1.0).encloses(c.get_global_rect()):
			out.append("%s %s" % [c.name, rect(c)])
	return "没有" if out.is_empty() else "，".join(out)


static func in_scroll(c: Node) -> bool:
	var p: Node = c.get_parent()
	while p:
		if p is ScrollContainer:
			return true
		p = p.get_parent()
	return false


static func all_nodes(root: Node) -> Array[Node]:
	var out: Array[Node] = [root]
	for child: Node in root.get_children():
		out.append_array(all_nodes(child))
	return out
