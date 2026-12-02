extends SceneTree
## 把项目里的脚本都载入一遍，看有没有编不过的。一个进程查完，比一个画面一个画面跑自测快：批量改完脚本先跑它，再跑自测。
## 用法：Godot --headless --path . -s res://tools/parse_scripts.gd [-- 目录 ...]
## 不给目录就查 DEFAULT_DIRS。编不过的列出来（上面还有 Godot 自己打的报错：哪一行、为什么），退出码 1。
## 只载入（编译），不新建、不运行。（从 CapitalHero 抄来的。）

const DEFAULT_DIRS: Array[String] = ["res://debug", "res://mockups", "res://screens", "res://scripts", "res://ui", "res://tests", "res://tools"]


## 自动加载（Game）在 _init 里还没登记，脚本里用到它会报“找不到 Game”；所以放在 _initialize 里查。
func _initialize() -> void:
	var dirs: Array[String] = []
	for arg: String in OS.get_cmdline_user_args():
		dirs.append(arg if arg.begins_with("res://") else "res://" + arg)
	if dirs.is_empty():
		dirs = DEFAULT_DIRS
	var files: Array[String] = []
	for dir: String in dirs:
		_collect(dir, files)
	var bad: PackedStringArray = []
	for path: String in files:
		var script: GDScript = load(path) as GDScript
		if script == null or not script.can_instantiate():
			bad.append(path)
	print("[parse] %d 个脚本（%s），编不过的：%s" % [files.size(), "、".join(dirs), "没有" if bad.is_empty() else "\n  " + "\n  ".join(bad)])
	quit(0 if bad.is_empty() else 1)


func _collect(dir: String, into: Array[String]) -> void:
	for f: String in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			into.append(dir.path_join(f))
	for sub: String in DirAccess.get_directories_at(dir):
		_collect(dir.path_join(sub), into)
