shader_type canvas_item;
// 霓虹 mockup 的背景（挂在全屏的 ColorRect 上，UV 0–1）：
// 上深下浅的夜色 + Tracklist 后面一团紫蓝光晕 + 地平线一道光 + 地平线以下的透视网格（往远处淡掉）
// + 四角压暗一点 + 一点点噪点（深色渐变不起色带）。
// 参数在 neon_bg.tres；Ctrl+D 的“背景”把 haze_strength / grid_strength / horizon_glow 设成 0 来关掉光晕、网格。

uniform vec4 top_color : source_color = vec4(0.02, 0.03, 0.09, 1.0);
uniform vec4 bottom_color : source_color = vec4(0.03, 0.05, 0.15, 1.0);

uniform vec4 haze_color : source_color = vec4(0.38, 0.24, 1.0, 1.0);
uniform float haze_strength : hint_range(0.0, 1.0) = 0.32;
uniform vec2 haze_center = vec2(0.5, 0.55);
// 光晕的半径（占画面宽、高的比例）。
uniform vec2 haze_radius = vec2(0.5, 0.42);

uniform vec4 grid_color : source_color = vec4(0.22, 0.38, 1.0, 1.0);
uniform float grid_strength : hint_range(0.0, 1.0) = 0.5;
// 地平线在画面多高（0 顶，1 底）。
uniform float horizon : hint_range(0.0, 1.0) = 0.6;
uniform float horizon_glow : hint_range(0.0, 1.0) = 0.35;
// 网格多密、往前走多快（0 不动）。
uniform float grid_density = 3.0;
uniform float grid_speed = 0.06;
uniform float aspect = 1.7778;
// 四角压暗多少。
uniform float vignette : hint_range(0.0, 1.0) = 0.4;

// 离最近的整数多远 → 1（在线上）到 0（不在线上），按屏幕像素抗锯齿。
float grid_line(float v, float width) {
	float d = abs(fract(v + 0.5) - 0.5);
	float w = fwidth(v) * width;
	return 1.0 - smoothstep(0.0, w, d);
}

void fragment() {
	vec2 uv = UV;
	vec3 col = mix(top_color.rgb, bottom_color.rgb, uv.y);

	vec2 hd = (uv - haze_center) / haze_radius;
	col += haze_color.rgb * haze_strength * exp(-dot(hd, hd) * 1.6);

	float below = uv.y - horizon;
	col += grid_color.rgb * horizon_glow * grid_strength * exp(-abs(below) * 38.0);

	if (below > 0.0) {
		float p = below / (1.0 - horizon);
		float depth = 1.0 / max(p, 0.002);
		float gx = (uv.x - 0.5) * aspect * depth * grid_density;
		float gz = depth * grid_density * 0.5 + TIME * grid_speed * grid_density;
		float line = max(grid_line(gx, 1.4), grid_line(gz, 1.4));
		float fade = smoothstep(0.0, 0.5, p);
		col += grid_color.rgb * line * fade * grid_strength;
	}

	vec2 vd = (uv - 0.5) * vec2(1.15, 1.45);
	col *= 1.0 - vignette * smoothstep(0.35, 1.0, length(vd));

	float noise = fract(sin(dot(FRAGCOORD.xy, vec2(12.9898, 78.233))) * 43758.5453);
	col += (noise - 0.5) * (1.5 / 255.0);
	COLOR = vec4(col, 1.0);
}
