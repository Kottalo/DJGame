extends Node
## 全局（自动加载 Game）：数据（音部、风格、组合、规则、关卡、开局的唱片箱）、还没定的规则开关、音效、tooltip 层、
## 鼠标中键拖着滚（DragScroll）。
## 调试工具（debug/）只在 debug 版里载入（命令行带 -- --as-release 可以在编辑器里模拟 release）。

## 规则开关、演奏速度变了（画面跟着刷新）。
signal options_changed

const PARTS_DIR := "res://data/parts/"
const GENRES_DIR := "res://data/genres/"
const COMBOS_DIR := "res://data/combos/"
const RULES_DIR := "res://data/rules/"
const STARTER_CRATE := "res://data/starter_crate.tres"
const FIRST_LEVEL := "res://data/levels/level_01.tres"
const SFX_DIR := "res://assets/audio/sfx/"
const DEBUG_TOOLS := "res://debug/debug_tools.gd"
const TIP_LAYER := preload("res://ui/tip_layer.tscn")
const SFX_VOICES := 6

## id → PartData
var parts: Dictionary = {}
## id → GenreData
var genres: Dictionary = {}
## 组合，按 order 排好。
var combos: Array[ComboData] = []
## 规则（叠、接、位置），按类、再按 order 排好。
var rules: Array[RuleData] = []
## 玩家的唱片箱（这一局的；同一种 Clip 可以有几张）。
var crate: Array[ClipData] = []
## 现在这一场。
var level: LevelData
## 钱币（买 Clip、Technic 用；商店还没做，顶栏先显示）。
var coins: int = 0

## ---- 还没定的规则（mockup：Ctrl+D 调试面板里切）----
## true：唱片箱里每张 Clip 一场只能放一次（像卡牌）；false：像 FL Studio 那样想放几次放几次。
var one_use: bool = true
## true：编排的时候就在每一段下面显示会凑成什么组合、算到哪些规则（红框标出打架的 Clip）。
var preview: bool = false
## 两个鼓合不合得来按什么算：&"groove" 节奏型不一样就打架、&"genre" 风格不一样就打架、&"any" 任何两个不一样的鼓都打架。
var drum_by: StringName = &"groove"
## 扣分的力度（扣分的规则 ×它）：0.5 轻、1 中、2 重。
var penalty_scale: float = 1.0
## 演奏速度（调试用：声音跟着变快）。
var speed: float = 1.0

var _sfx: Dictionary = {}
var _voices: Array[AudioStreamPlayer] = []
var _next_voice: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_data()
	for i: int in SFX_VOICES:
		var voice := AudioStreamPlayer.new()
		voice.bus = &"SFX"
		add_child(voice)
		_voices.append(voice)
	add_child(TIP_LAYER.instantiate())
	# 鼠标中键拖着滚（所有的 ScrollContainer）
	var drag := DragScroll.new()
	drag.name = "DragScroll"
	add_child(drag)
	if debug_enabled():
		var tools: Node = (load(DEBUG_TOOLS) as GDScript).new()
		tools.name = "DebugTools"
		get_tree().root.add_child.call_deferred(tools)


func debug_enabled() -> bool:
	return OS.is_debug_build() and ResourceLoader.exists(DEBUG_TOOLS) and not OS.get_cmdline_user_args().has("--as-release")


func part(id: StringName) -> PartData:
	return parts.get(id)


func genre(id: StringName) -> GenreData:
	return genres.get(id)


## 放一个界面音效（assets/audio/sfx/<name>.wav）。几个声音轮着用，同时响的不会互相掐掉。
func sfx(sound: String, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	var stream: AudioStream = _sfx.get(sound)
	if stream == null:
		push_warning("[Game] 没有这个音效：%s" % sound)
		return
	var voice: AudioStreamPlayer = _voices[_next_voice]
	_next_voice = (_next_voice + 1) % _voices.size()
	voice.stream = stream
	voice.volume_db = volume_db
	voice.pitch_scale = pitch
	voice.play()


func set_one_use(value: bool) -> void:
	one_use = value
	options_changed.emit()


func set_preview(value: bool) -> void:
	preview = value
	options_changed.emit()


func set_drum_by(value: StringName) -> void:
	drum_by = value
	options_changed.emit()


func set_penalty_scale(value: float) -> void:
	penalty_scale = value
	options_changed.emit()


## 结算用的规则（按现在的开关）。
func rulebook() -> Scorer.Rulebook:
	return Scorer.Rulebook.new(combos, rules, drum_by, penalty_scale)


## 这一场的目标分（调试面板里试几种；只改内存里的这一份，不存回 .tres）。
func set_target(value: int) -> void:
	if level:
		level.target = value
	options_changed.emit()


## 演奏速度：Tween、计时跟着 Engine.time_scale 变快，演出的声音在画面里跟着调 pitch_scale。
func set_speed(value: float) -> void:
	speed = value
	Engine.time_scale = value
	options_changed.emit()


func _load_data() -> void:
	for r: Resource in _load_dir(PARTS_DIR):
		var p: PartData = r as PartData
		if p:
			parts[p.id] = p
	for r: Resource in _load_dir(GENRES_DIR):
		var g: GenreData = r as GenreData
		if g:
			genres[g.id] = g
	for r: Resource in _load_dir(COMBOS_DIR):
		if r is ComboData:
			combos.append(r)
	combos.sort_custom(func(a: ComboData, b: ComboData) -> bool: return a.order < b.order)
	for r: Resource in _load_dir(RULES_DIR):
		if r is RuleData:
			rules.append(r)
	rules.sort_custom(func(a: RuleData, b: RuleData) -> bool:
		return a.group() < b.group() or (a.group() == b.group() and a.order < b.order))
	if ResourceLoader.exists(STARTER_CRATE):
		crate = (load(STARTER_CRATE) as CrateData).clips.duplicate()
	if ResourceLoader.exists(FIRST_LEVEL):
		level = load(FIRST_LEVEL)
	for f: String in ResourceLoader.list_directory(SFX_DIR):
		if f.get_extension() == "wav":
			_sfx[f.get_basename()] = load(SFX_DIR + f)


func _load_dir(dir: String) -> Array[Resource]:
	var out: Array[Resource] = []
	for f: String in ResourceLoader.list_directory(dir):
		if f.ends_with("/"):
			continue
		var r: Resource = load(dir + f)
		if r:
			out.append(r)
	return out
