shader_type canvas_item;
// 卡片的质感（挂在卡片形状的 Panel 上）：顶上一道高光，往下慢慢压暗。
// 颜色是 Panel 的 self_modulate（音部的霓虹色），形状是主题里的 StyleBox（切角 / 圆角 / 直角）。
// height 由卡片的脚本按自己的高度设（每张卡片一份材质：resource_local_to_scene）。

uniform float height = 104.0;
// 高光多亮、从顶上到多深的地方淡没（占卡片高度的比例）。
uniform float shine : hint_range(0.0, 1.0) = 0.2;
uniform float shine_end : hint_range(0.01, 1.0) = 0.45;
// 到底部压暗多少。
uniform float shade : hint_range(0.0, 1.0) = 0.3;

varying float t;

void vertex() {
	t = VERTEX.y / max(height, 1.0);
}

void fragment() {
	float k = clamp(t, 0.0, 1.0);
	vec3 c = COLOR.rgb * (1.0 - shade * k);
	c += vec3(shine) * (1.0 - smoothstep(0.0, shine_end, k));
	COLOR.rgb = c;
}
