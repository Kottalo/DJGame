shader_type canvas_item;
// 一张黑胶唱片（Technic 用）：画在一个正方形的 ColorRect 上，唱片在正中间，四周留出一圈画外面的光。
// 由外到里：外面一圈这张牌颜色的光 → 唱片边上一圈亮边 → 黑色的纹路（一圈圈细纹 + 两道对着的反光）
// → 中间彩色的圆标（中心亮、边上暗，往纹路上透一点光）→ 中心的小孔。
// 有图（has_art）的时候换成画片唱片：图铺满整张唱片，见下面 label_art。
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
// 有图的唱片（画片唱片，用户 2026-12-02 定的）：图（卡牌那种图片，SpriteCook 生成的，铺满整张、主体在正中间）
// 铺满整张唱片，不画彩色圆标；纹路和反光淡淡地压在图上，边上一圈黑边，中间一个小孔。has_art 是 1 就这样画。
uniform sampler2D label_art : source_color, filter_linear_mipmap;
uniform float has_art = 0.0;
// 唱片框住图的多大一块（从图的中心量的半径，贴图的边是 0.5）。
uniform float art_radius = 0.46;
// 中间的小孔（有图的时候）。
uniform float art_hole = 0.035;
// 压在图上的纹路、反光多重（比没图的唱片淡，图要看得清）。
uniform float art_grooves = 0.12;
uniform float art_sheen = 0.18;
// 边上那圈黑边多宽。
uniform float art_edge = 0.026;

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
	lab = mix(lab, accent.rgb * 0.45, smoothstep(label - 0.006, label - 0.0, r));

	vec3 col = mix(vinyl, lab, label_mask);
	col = mix(col, vec3(0.02, 0.02, 0.03), hole_mask);

	if (has_art > 0.5) {
		vec3 art = texture(label_art, p / disc * art_radius + 0.5).rgb;
		// 纹路（孔边上和黑边里没有）、两道反光。
		float art_zone = smoothstep(art_hole + 0.02, art_hole + 0.04, r);
		art *= 1.0 - art_grooves * mix(0.5, fine, fade) * art_zone;
		art += mix(vec3(1.0), accent.rgb, 0.35) * art_sheen * s * art_zone;
		// 边上一圈黑边，外面再一圈亮边。
		art = mix(art, vec3(0.03, 0.03, 0.045), smoothstep(disc - art_edge - aa, disc - art_edge + aa, r));
		art += vec3(0.16) * rim;
		// 中间的小孔：一圈黑边（和图的粗轮廓线一样），里面是夜空的深蓝。
		float hole_ring = 1.0 - smoothstep(art_hole + 0.01 - aa, art_hole + 0.01 + aa, r);
		art = mix(art, vec3(0.02, 0.02, 0.03), hole_ring);
		art = mix(art, vec3(0.05, 0.05, 0.13), 1.0 - smoothstep(art_hole - aa, art_hole + aa, r));
		col = art;
	}

	// 外面的光（指数衰减，只在唱片外面）。
	float halo = glow * exp(-max(r - disc, 0.0) / glow_size) * (1.0 - disc_mask) * (1.0 - smoothstep(0.42, 0.5, r));
	float alpha = max(disc_mask, halo * accent.a);
	vec3 rgb = mix(accent.rgb, col, disc_mask);
	COLOR = vec4(rgb, alpha);
}
