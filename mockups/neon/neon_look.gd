class_name NeonLook
extends Resource
## 霓虹 mockup 的几个“旋钮”（Ctrl+D 里切的就是这些）。画面按它调好主题里的 StyleBox、卡片的材质和背景的材质：
## - 卡片的颜色从音部数据（data/parts/ 的 color）来，按 min_saturation / min_value 提亮成霓虹色；底色亮的配深色字。
## - 卡片质感：顶上一道高光（shine）、往下压暗（shade），两个都是 0 就是平涂。
## - 发光：主题里每个会发光的 StyleBox 的光（shadow）乘上 glow。
## - 角：切角 / 圆角 / 直角，主题里的 StyleBox 和虚线框一起换。
## - 背景：纯色 / 加光晕 / 光晕加透视网格。
## 形状、边框、光的大小这些细节写在 neon_theme.tres，背景的颜色和网格写在 neon_bg.tres，改细节改那两个文件。

enum CornerStyle { CHAMFER, ROUND, SQUARE }
enum Backdrop { PLAIN, HAZE, GRID }

## 亮的底色上的字。
const INK_DARK := Color(0.035, 0.05, 0.14)

## 音部颜色提亮：饱和度至少这么多、亮度至少这么多（数据里的颜色偏柔和，霓虹要更艳）。灰的（FX）不加饱和度。
@export_range(0.0, 1.0) var min_saturation: float = 0.72
@export_range(0.0, 1.0) var min_value: float = 0.96
## 卡片顶上的高光多亮。
@export_range(0.0, 1.0) var shine: float = 0.2
## 卡片往下压暗多少。
@export_range(0.0, 1.0) var shade: float = 0.3
## 发光：0 关，1 照主题里写的。
@export_range(0.0, 2.0) var glow: float = 1.0
@export var corner: CornerStyle = CornerStyle.CHAMFER
@export var backdrop: Backdrop = Backdrop.GRID
## 示例 Technic 的颜色（一张一个，轮着用）。
@export var accents: Array[Color] = [Color(1, 0.18, 0.69), Color(0.25, 1, 0.45), Color(0.16, 0.85, 1)]


## 音部颜色 → 卡片的霓虹色。
func neon(c: Color) -> Color:
	var s: float = c.s if c.s < 0.15 else maxf(c.s, min_saturation)
	return Color.from_hsv(c.h, s, maxf(c.v, min_value), c.a)


## 底色上的字用深色还是白色（亮的底用深色）。
func ink_on(c: Color) -> Color:
	return INK_DARK if c.get_luminance() > 0.6 else Color.WHITE


func flat() -> bool:
	return is_zero_approx(shine) and is_zero_approx(shade)
