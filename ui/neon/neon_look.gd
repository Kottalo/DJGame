class_name NeonLook
extends Resource
## 霓虹 mockup 的几个“旋钮”（Ctrl+D 里切的就是这些），和 Clip 卡片的颜色怎么从音部颜色算出来。
## - Clip 卡片：颜色从音部数据（data/parts/ 的 color）来。paint() 算出一张卡片要用的几个颜色：
##   平涂（用户定的默认：一整块提亮的音部色）/ 渐变（往下颜色偏向蓝紫、压暗一些）/ 深色（深色玻璃底、霓虹色的边和字）。
## - 发光：主题里每个 NeonStyleBox 的 glow_strength 乘上 glow。
## - 面板的角：切角 / 圆角 / 直角（Clip 卡片不跟着变：用户定了 Clip 是圆角）。
## - 背景：纯色 / 加光晕 / 光晕加透视网格。
## 形状、边框、光的大小这些细节写在 neon_theme.tres（NeonStyleBox），背景的颜色和网格写在 neon_bg.tres。

enum PanelCorner { CHAMFER, ROUND, SQUARE }
enum Backdrop { PLAIN, HAZE, GRID }
enum Tile { GRADIENT, FLAT, DARK }

## 亮的底色上的字。
const INK_DARK := Color(0.035, 0.05, 0.14)
## 深色卡片的底是这个颜色掺一点音部色。
const NIGHT := Color(0.04, 0.055, 0.15)
## 渐变往哪个色相偏（蓝紫）。
const DEEP_HUE := 0.72

## 用户定了平涂（2026-12-02）；另外两种还留在 Ctrl+D 里。
@export var tile: Tile = Tile.FLAT
## 音部颜色提亮：饱和度至少这么多、亮度至少这么多（数据里的颜色偏柔和，霓虹要更艳）。灰的（FX）不加饱和度。
@export_range(0.0, 1.0) var min_saturation: float = 0.74
@export_range(0.0, 1.0) var min_value: float = 0.98
## 渐变：底下的颜色往蓝紫偏多少（0 不偏，1 偏到底）、压暗到多少。
@export_range(0.0, 1.0) var hue_shift: float = 0.3
@export_range(0.0, 1.0) var depth: float = 0.66
## 顶上的颜色亮到多少以上就用深色字。
@export_range(0.0, 1.0) var dark_ink_above: float = 0.66
## 用深色字的（亮色）卡片，底下少压暗一些：压得太暗颜色会发闷（黄的变棕）。0 和别的一样，1 完全不压。
@export_range(0.0, 1.0) var bright_keep: float = 0.6
## 发光：0 关，1 照主题里写的。
@export_range(0.0, 2.0) var glow: float = 1.0
@export var corner: PanelCorner = PanelCorner.CHAMFER
@export var backdrop: Backdrop = Backdrop.GRID
## 示例 Technic 的颜色（一张一个，轮着用）。
@export var accents: Array[Color] = [Color(1, 0.22, 0.72), Color(0.25, 1, 0.5), Color(0.16, 0.85, 1)]

## 上好色的 StyleBox（同一种颜色的卡片共用一份）。旋钮变了以后 forget() 清掉重做。
var _boxes: Dictionary = {}


## 一张卡片要用的颜色。
class Paint:
	## 底色（上、下）。
	var top: Color
	var bottom: Color
	## 描边（上、下）。
	var rim_top: Color
	var rim_bottom: Color
	## 外面的光。
	var glow: Color
	## 名字、风格的字。
	var ink: Color
	## 音部标签、图标的颜色。
	var accent: Color
	## 字下面要不要一点影子（白字才要）。
	var text_shadow: bool
	## 图标那个圆片的颜色（实色卡片是白的，深色卡片跟着音部色）。
	var chip: Color = Color.WHITE
	## 圆片里的字（以后是图标）的颜色。
	var letter: Color = Color.WHITE
	## 卡片边缘往里透的光：颜色，和比主题里写的强多少倍。
	var inner: Color = Color.WHITE
	var inner_boost: float = 1.0


## 音部颜色 → 提亮的霓虹色。
func neon(c: Color) -> Color:
	if c.s < 0.15:
		# 灰的（FX）：珍珠白，带一点蓝
		return Color.from_hsv(0.62, 0.1, 1.0, c.a)
	return Color.from_hsv(c.h, maxf(c.s, min_saturation), maxf(c.v, min_value), c.a)


func paint(part_color: Color) -> Paint:
	var p := Paint.new()
	var base: Color = neon(part_color)
	p.glow = base
	if tile == Tile.DARK:
		# 深色玻璃：底只掺一点点音部色，颜色靠描边和里外的光
		p.top = Color(NIGHT.lerp(base, 0.13), 0.96)
		p.bottom = Color(NIGHT.lerp(base, 0.04), 0.96)
		p.rim_top = base.lerp(Color.WHITE, 0.3)
		p.rim_bottom = Color(base, 0.65)
		p.inner = base
		p.inner_boost = 2.2
		p.ink = Color.WHITE
		p.accent = base.lerp(Color.WHITE, 0.2)
		p.chip = p.accent
		p.letter = p.accent
		p.text_shadow = false
		return p
	p.top = base
	p.bottom = base
	var dark: bool = base.get_luminance() > dark_ink_above
	if tile == Tile.GRADIENT:
		p.top = base.lerp(Color.WHITE, 0.06)
		var turn: float = wrapf(DEEP_HUE - base.h, -0.5, 0.5) * hue_shift
		var keep: float = lerpf(depth, 1.0, bright_keep) if dark else depth
		p.bottom = Color.from_hsv(wrapf(base.h + turn, 0.0, 1.0), minf(1.0, maxf(base.s, 0.3) * 1.12), base.v * keep)
	p.rim_top = Color(p.top.lerp(Color.WHITE, 0.6), 0.95)
	p.rim_bottom = Color(p.bottom.lerp(Color.WHITE, 0.2), 0.55)
	p.ink = INK_DARK if dark else Color.WHITE
	p.accent = p.ink
	p.letter = Color(INK_DARK, 0.9) if dark else Color.WHITE
	p.text_shadow = not dark
	return p


## 旋钮变了：上好色的 StyleBox 都重做。
func forget() -> void:
	_boxes.clear()


## 卡片的形状（主题里的 TileShape）上好这张卡片的颜色。
func shape_box(base: NeonStyleBox, p: Paint) -> NeonStyleBox:
	var key: String = "shape:%d:%s:%s:%s" % [base.get_instance_id(), p.top.to_html(), p.bottom.to_html(), p.rim_top.to_html()]
	if not _boxes.has(key):
		var box: NeonStyleBox = base.duplicate()
		box.fill_top = p.top
		box.fill_bottom = p.bottom
		box.border_top = p.rim_top
		box.border_bottom = p.rim_bottom
		box.glow_color = Color(p.inner, base.glow_color.a)
		box.inner_glow_strength = base.inner_glow_strength * p.inner_boost
		_boxes[key] = box
	return _boxes[key]


## 卡片外面的光（主题里的 TileGlow）换成这张卡片的颜色（多亮照主题里写的）。
func glow_box(base: NeonStyleBox, p: Paint) -> NeonStyleBox:
	var key: String = "glow:%d:%s" % [base.get_instance_id(), p.glow.to_html()]
	if not _boxes.has(key):
		var box: NeonStyleBox = base.duplicate()
		box.glow_color = Color(p.glow, base.glow_color.a)
		_boxes[key] = box
	return _boxes[key]
