shader_type canvas_item;
// 一张黑胶唱片（Technic 用）：画在一个正方形的 ColorRect 上，唱片在正中间，四周留出一圈画外面的光。
// 由外到里：外面一圈这张牌颜色的光 → 唱片边上一圈亮边 → 黑色的纹路（一圈圈细纹 + 两道对着的反光）
// → 中间彩色的圆标（中心亮、边上暗，往纹路上透一点光）→ 中心的小孔。
// 尺寸都是 UV 里的半径（0.5 = 正方形的边）。颜色（accent）每张牌不同，材质是 local_to_scene 的。

uniform vec4 accent : source_color = vec4(1.0, 0.3, 0.8, 1.0);
// 唱片的半径；外面到 0.5 是画光的地方。
uniform float disc = 0.42;
// 圆标的半径。
uniform float label = 0.17;
uniform float hole = 0.012;
// 纹路：半径方向每 1.0 有几圈（细纹）。
uniform float grooves = 260.0;
uniform float groove_strength = 0.035;
// 反光：角度（弧度）、多亮、多窄。
uniform float sheen_angle = -0.75;
uniform float sheen = 0.2;
uniform float sheen_sharpness = 10.0;
// 外面的光：多亮、多宽（UV）。
uniform float glow = 0.55;
uniform float glow_size = 0.03;
// 圆标往纹路上透的光。
uniform float label_bleed = 0.35;

void fragment() {
	vec2 p = UV - 0.5;
	float r = length(p);
	float aa = max(fwidth(r), 1e-4);
	float a = atan(p.y, p.x);

	float disc_mask = 1.0 - smoothstep(disc - aa, disc + aa, r);
	float label_mask = 1.0 - smoothstep(label - aa, label + aa, r);
	float hole_mask = 1.0 - smoothstep(hole - aa, hole + aa, r);
	// 有纹路的那一圈（圆标外面、边以里）。
	float zone = smoothstep(label + 0.012, label + 0.03, r) * (1.0 - smoothstep(disc - 0.035, disc - 0.015, r));

	// 黑色的底，纹路一圈亮一圈暗（离得远的时候用 aa 把细纹抹平，免得闪）。
	vec3 vinyl = vec3(0.03, 0.03, 0.045);
	float fine = 0.5 + 0.5 * sin(r * grooves * 6.2831853);
	float fade = clamp(1.0 - aa * grooves * 2.0, 0.0, 1.0);
	vinyl += vec3(groove_strength) * mix(0.5, fine, fade) * zone;
	// 几道粗一点的分轨缝。
	float tracks = smoothstep(0.92, 1.0, 0.5 + 0.5 * sin(r * 34.0 * 6.2831853));
	vinyl -= vec3(0.02) * tracks * zone;
	// 两道对着的反光（随角度），带一点这张牌的颜色。
	float s = pow(abs(cos(a - sheen_angle)), sheen_sharpness);
	vinyl += mix(vec3(1.0), accent.rgb, 0.35) * sheen * s * zone;
	// 圆标透到纹路上的光。
	vinyl += accent.rgb * label_bleed * exp(-max(r - label, 0.0) / 0.025) * zone;
	// 边上一圈亮边。
	float rim = smoothstep(disc - 0.022, disc - 0.006, r) * disc_mask;
	vinyl += vec3(0.16) * rim;

	// 圆标：中心亮、边上暗，最外面一圈细的深色边。
	vec3 lab = mix(accent.rgb * 1.2, accent.rgb * 0.78, smoothstep(0.0, label, r));
	lab = mix(lab, accent.rgb * 0.45, smoothstep(label - 0.012, label - 0.002, r));

	vec3 col = mix(vinyl, lab, label_mask);
	col = mix(col, vec3(0.02, 0.02, 0.03), hole_mask);

	// 外面的光（指数衰减，只在唱片外面）。
	float halo = glow * exp(-max(r - disc, 0.0) / glow_size) * (1.0 - disc_mask) * (1.0 - smoothstep(0.42, 0.5, r));
	float alpha = max(disc_mask, halo * accent.a);
	vec3 rgb = mix(accent.rgb, col, disc_mask);
	COLOR = vec4(rgb, alpha);
}
