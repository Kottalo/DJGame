extends Control
## 霓虹 mockup 的调试面板（Ctrl+D；只在 debug 版里有，由 debug/debug_overlay.gd 按画面的 debug_panel_scene() 换上）。
## 四个旋钮：发光（关 / 弱 / 强）、Clip 卡片（渐变 / 平涂 / 深色）、面板的角（切角 / 圆角 / 直角）、
## 背景（纯色 / 光晕 / 光晕加网格）。Clip 卡片的角不在这里：用户定了是圆角。
## 按钮都在 neon_debug_panel.tscn 里摆好，按了调当前画面的 set_glow / set_tile / set_corner / set_backdrop。

signal closed

@onready var _glows: Dictionary = {0.0: %GlowOff, 0.5: %GlowLow, 1.0: %GlowHigh}
@onready var _tiles: Dictionary = {NeonLook.Tile.GRADIENT: %TileGradient, NeonLook.Tile.FLAT: %TileFlat, NeonLook.Tile.DARK: %TileDark}
@onready var _corners: Dictionary = {NeonLook.PanelCorner.CHAMFER: %CornerCut, NeonLook.PanelCorner.ROUND: %CornerRound, NeonLook.PanelCorner.SQUARE: %CornerSquare}
@onready var _backdrops: Dictionary = {NeonLook.Backdrop.PLAIN: %BgPlain, NeonLook.Backdrop.HAZE: %BgHaze, NeonLook.Backdrop.GRID: %BgGrid}


func _ready() -> void:
	for value: float in _glows:
		(_glows[value] as Button).pressed.connect(_call.bind(&"set_glow", value))
	for value: int in _tiles:
		(_tiles[value] as Button).pressed.connect(_call.bind(&"set_tile", value))
	for value: int in _corners:
		(_corners[value] as Button).pressed.connect(_call.bind(&"set_corner", value))
	for value: int in _backdrops:
		(_backdrops[value] as Button).pressed.connect(_call.bind(&"set_backdrop", value))
	(%Close as Button).pressed.connect(closed.emit)


## 打开时：按下的按钮对上现在的样子。
func refresh() -> void:
	var look: NeonLook = _look()
	if look == null:
		return
	for value: float in _glows:
		(_glows[value] as Button).set_pressed_no_signal(is_equal_approx(value, look.glow))
	for value: int in _tiles:
		(_tiles[value] as Button).set_pressed_no_signal(value == look.tile)
	for value: int in _corners:
		(_corners[value] as Button).set_pressed_no_signal(value == look.corner)
	for value: int in _backdrops:
		(_backdrops[value] as Button).set_pressed_no_signal(value == look.backdrop)


func _look() -> NeonLook:
	var scene: Node = get_tree().current_scene
	return scene.get(&"look") as NeonLook if scene else null


func _call(method: StringName, value: Variant) -> void:
	var scene: Node = get_tree().current_scene
	if scene and scene.has_method(method):
		scene.call(method, value)
	refresh()
