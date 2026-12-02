// 卡片悬停时扫过去的一道斜光（NeonTile 的 %Sheen）：裁在圆角矩形里，加亮叠上去。
// sweep 是光带中间在卡片上的位置（0 左边、1 右边；从 -0.4 扫到 1.4），脚本用 tween 推。
shader_type canvas_item;
render_mode blend_add;

uniform vec2 rect_size = vec2(320.0, 104.0);
uniform float radius = 14.0;
uniform float sweep = -1.0;
// 光带多宽（占卡片宽度）、多亮、多斜（每往上一个卡片高度，往右挪多少个卡片高度）。
uniform float band = 0.16;
uniform float strength = 0.42;
uniform float slant = 0.55;

float rounded_box(vec2 p, vec2 half_size, float r) {
	vec2 q = abs(p) - half_size + vec2(r);
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	vec2 p = UV * rect_size;
	float inside = clamp(0.5 - rounded_box(p - rect_size * 0.5, rect_size * 0.5, radius), 0.0, 1.0);
	float x = UV.x + (1.0 - UV.y) * slant * rect_size.y / rect_size.x;
	float d = abs(x - sweep) / band;
	// 中间一道亮的，旁边一层淡的
	float light = (1.0 - smoothstep(0.0, 0.35, d)) * 0.8 + (1.0 - smoothstep(0.0, 1.0, d)) * 0.35;
	COLOR = vec4(vec3(1.0), light * strength * inside);
}
