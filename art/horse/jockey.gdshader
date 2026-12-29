shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// 分區：0 身 1 袖 2 褲 3 靴 4 膚 5 帽 6 護目鏡（戴上）7 手套 8 鞭 9 臉 10 護目鏡（推到帽上）11、12 鬆緊帶 13 下巴帶 14 頭髮 15 馬尾
// UV = (繞身角度 -1..1, 高度 0..1)；臉的 UV = 頭部正面座標，單位 10 cm
uniform vec3 silk : source_color = vec3(0.8, 0.1, 0.1);
uniform vec3 silk2 : source_color = vec3(0.95);
uniform vec3 cap : source_color = vec3(0.95);
uniform vec3 skin : source_color = vec3(0.78, 0.55, 0.42);
uniform vec3 hair : source_color = vec3(0.03, 0.022, 0.018);
uniform vec3 iris : source_color = vec3(0.10, 0.05, 0.025);
uniform float brow = 0.5;         // 眉毛粗細 0 到 1
uniform float female = 0.0;       // 0 男 1 女
uniform bool long_hair = false;   // 馬尾
uniform float sway = 0.0;         // 馬尾隨步伐擺動 -1 到 1
uniform float smile = 0.0;        // 嘴角上揚 0 到 1
uniform bool goggles = false;     // 護目鏡：戴上或推到帽上
uniform int pattern = 0;          // 0 素 1 橫條 2 直條 3 圓點 4 一字 5 斜紋 6 菱格
uniform bool sleeve_stripe = false;
uniform bool whip = true;          // 落馬時鞭子脫手
uniform float dirt : hint_range(0, 1) = 0.0;
varying flat int part;
void vertex() {
	part = int(COLOR.r * 25.5 + 0.5);
	if ((part == 6 || part == 11) && !goggles || (part == 10 || part == 12) && goggles) VERTEX = vec3(0.0, 1.0, 0.0);      // 收成一點，不畫
	if (part == 15) { if (long_hair) VERTEX.y = max(VERTEX.y + sway * 0.045 * UV.y * UV.y, 0.03); else VERTEX = vec3(0.0, 1.0, 0.0); }
}
// 二次元臉：p 單位公尺，x 為左右、y = 0 在鼻樑下緣。大眼、小鼻、小嘴；female 影響眼型與唇色
vec3 face(vec2 p, inout float r) {
	float ax = abs(p.x); float w = 0.0003 + fwidth(p.y) * 0.7; vec3 c = skin; float f = female;
	vec3 shade = skin * vec3(0.84, 0.66, 0.64);
	c = mix(c, shade, 0.55 * smoothstep(0.024, 0.034, p.y));                                                                                    // 瀏海落在額頭的影子
	c = mix(c, skin * vec3(1.05, 0.72, 0.70), (0.20 + 0.25 * f) * smoothstep(0.017, 0.002, length((vec2(ax, p.y) - vec2(0.041, -0.017)) * vec2(0.8, 1.35))));      // 腮紅
	c = mix(c, shade * 0.86, 0.75 * smoothstep(0.0016 + w, 0.0002, length((p - vec2(0.0012, -0.0165)) * vec2(0.6, 1.0))));                      // 鼻尖只點一筆
	// 眼
	float hw = mix(0.0152, 0.0162, f); float u = (ax - 0.0315) / hw; float q = clamp(1.0 - pow(abs(u), 2.6), 0.0, 1.0); float tilt = mix(0.0022, 0.0010, f) * u;
	float ey = p.y - 0.0035 - tilt; float top = mix(0.0098, 0.0128, f) * pow(q, 0.62); float bot = mix(0.0072, 0.0092, f) * pow(clamp(1.0 - u * u, 0.0, 1.0), 0.60);
	float open = smoothstep(top + w, top - w, ey) * smoothstep(-bot - w, -bot + w, ey) * step(abs(u), 1.0);
	vec2 e = vec2(p.x - sign(p.x) * 0.0310, p.y - 0.0045); vec2 is = vec2(mix(0.0082, 0.0094, f), mix(0.0112, 0.0134, f)); float d = length(e / is); float aw = w / is.x; float v = clamp(e.y / is.y * 0.5 + 0.5, 0.0, 1.0);
	vec3 ir = mix(iris * 1.55 + 0.06, iris * 0.30, smoothstep(0.15, 0.85, v)); ir = mix(ir, iris * 0.16, smoothstep(0.80 - aw, 0.94, d)); ir = mix(ir, iris * 0.08, smoothstep(0.44 + aw, 0.40 - aw, length((e - vec2(0.0, 0.0008)) / is * vec2(1.0, 0.95))));
	ir += iris * 0.9 * smoothstep(0.5, 0.0, length((e - vec2(0.0, -is.y * 0.62)) / is * vec2(0.9, 1.6)));                                       // 虹膜下緣透亮
	vec3 eye = mix(vec3(0.88, 0.89, 0.93), ir, smoothstep(1.0 + aw, 1.0 - aw, d)); eye *= 1.0 - 0.35 * smoothstep(top - 0.0045, top, ey);
	eye = mix(eye, vec3(1.0), smoothstep(1.0 + w * 300.0, 1.0 - w * 300.0, length((e - vec2(-0.0030, 0.0046)) / vec2(0.0027, 0.0033)))); eye = mix(eye, vec3(0.95), 0.9 * smoothstep(1.0 + w * 500.0, 1.0 - w * 500.0, length((e - vec2(0.0032, -0.0050)) / vec2(0.0014, 0.0016))));
	c = mix(c, eye, open); r = mix(r, 0.35, open);
	vec3 lash = mix(vec3(0.022, 0.014, 0.018), hair * 0.35, 0.35);
	float th = mix(0.0011, 0.0030, smoothstep(-1.0, 0.7, u)) * mix(0.9, 1.15, f) * (1.0 - 0.55 * smoothstep(0.80, 1.02, u)); float wing = smoothstep(0.6, 1.0, u); float lid = ey - top - wing * 0.0016 * f;
	c = mix(c, lash, smoothstep(th + w, th - w, lid) * smoothstep(-0.0008 - w, -0.0008 + w, lid + 0.0004) * smoothstep(1.03, 0.97, u) * smoothstep(-1.04, -0.96, u));                                             // 上睫毛，外側較粗
	c = mix(c, lash, 0.65 * smoothstep(0.0006 + w, 0.0, abs(ey + bot)) * smoothstep(-0.1, 0.5, u) * step(u, 1.0));                               // 下睫毛
	c = mix(c, shade * 0.8, 0.7 * smoothstep(0.0005 + w, 0.0, abs(ey - top - 0.0048)) * smoothstep(0.95, 0.6, abs(u - 0.05)));                    // 雙眼皮
	// 眉
	float bx = (ax - 0.0320) / 0.0165; float by = p.y - mix(0.0225, 0.0262, f) - 0.0022 * bx * mix(1.6, 0.2, f) + 0.0020 * bx * bx; float bh = mix(0.0013, 0.0021, brow) * mix(1.0, 0.65, f) * smoothstep(1.05, 0.2, bx); c = mix(c, hair * 0.6, 0.9 * smoothstep(bh + w, bh - w, abs(by)) * step(abs(bx), 1.0));
	// 嘴：平時一條短弧，笑時嘴角上揚並微張
	float lw = mix(0.0092, 0.0135, smile); float mx = clamp(ax / lw, 0.0, 1.0); float my = -0.0415 + mix(0.0006, 0.0042, smile) * mx * mx; float dy = p.y - my; float gape = 0.0072 * smoothstep(0.55, 1.0, smile) * sqrt(1.0 - mx * mx);
	c = mix(c, mix(vec3(0.42, 0.10, 0.10), vec3(0.80, 0.34, 0.34), smoothstep(-0.0030, -0.0055, dy)), smoothstep(-gape - w, -gape + w, dy) * step(dy, 0.0) * step(ax, lw) * step(0.0004, gape)); c = mix(c, vec3(0.92), step(0.0016, gape) * smoothstep(-0.0019 - w, -0.0019 + w, dy) * step(dy, 0.0) * step(mx, 0.80));
	c = mix(c, skin * vec3(0.92, 0.50, 0.50), 0.55 * f * smoothstep(0.0024, 0.0008, abs(dy + 0.0030 + gape)) * smoothstep(0.75, 0.35, mx) * (1.0 - step(0.0004, gape)));
	c = mix(c, vec3(0.20, 0.06, 0.06), 0.9 * smoothstep(0.0006 + w, 0.0, abs(dy)) * smoothstep(1.0, 0.86, ax / lw));
	return c;
}
float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }
float splat(vec2 p) {
	// 濺點：每格一滴，大小不一
	vec2 i = floor(p); vec2 o = vec2(hash(i), hash(i + 7.3)) * 0.5 + 0.25; float r = 0.12 + 0.30 * hash(i + 3.1);
	return 1.0 - smoothstep(r * 0.75, r, length(fract(p) - o));
}
void fragment() {
	vec3 c; float r = 0.6; float s = 0.3; vec2 u = UV; vec3 flat_light = vec3(0.0);
	if (part == 0) {
		float m = 0.0;
		if (pattern == 1) m = step(0.5, fract(u.y * 3.5));
		else if (pattern == 2) m = step(0.5, fract(u.x * 5.0 + 0.25));
		else if (pattern == 3) { vec2 g = vec2(u.x * 6.0, u.y * 6.0); g.x += 0.5 * mod(floor(g.y), 2.0); m = step(length(fract(g) - 0.5), 0.27); }
		else if (pattern == 4) m = step(abs(u.y - 0.55), 0.13);
		else if (pattern == 5) m = step(0.5, fract(u.x * 2.0 + u.y * 2.0));
		else if (pattern == 6) { vec2 g = abs(fract(vec2(u.x * 4.0, u.y * 2.5)) - 0.5); m = step(g.x + g.y, 0.4); }
		c = mix(silk, silk2, m); r = 0.42; s = 0.45;
		if (u.y > 1.0) { c = skin * 0.84; r = 0.75; s = 0.15; flat_light = c * 0.40; }
		if (u.y < 0.02) { c = vec3(0.82, 0.82, 0.80); r = 0.7; s = 0.3; }
	} else if (part == 1) { c = mix(silk, silk2, sleeve_stripe ? step(0.5, fract(u.y * 4.0)) : 0.0); r = 0.42; s = 0.45; }
	else if (part == 2) {
		c = vec3(0.82, 0.82, 0.80); r = 0.7;
		if (u.y < -1.20) { c = vec3(0.03, 0.026, 0.024); r = 0.3; s = 0.6; }
	}
	else if (part == 3) { c = vec3(0.03, 0.026, 0.024); r = 0.3; s = 0.6; }
	else if (part == 4) { c = skin * 0.84; r = 0.75; s = 0.15; }
	else if (part == 5) {
		c = cap; r = 0.32; s = 0.5; float f = abs(fract(u.x * 3.0 + 0.5) - 0.5) / 3.0 * cos(min(u.y * 1.6, 1.5)); float w = fwidth(u.x) + 0.0001;      // 六片帽布的接縫
		if (u.y < 0.93 && u.y > 0.15) c *= 1.0 - 0.30 * smoothstep(0.006 + w, 0.002, f) * smoothstep(0.05, 0.01, w);
	}
	else if (part == 9) { r = 0.75; s = 0.15; c = face(u * 0.1, r) * 0.84; }
	else if (part >= 14) {      // 頭髮：髮束內的細絲，加一圈亮帶
		float a = fract(u.x / 1.7 + 0.294) * 1.7 - 0.5; float k = 0.5 + 0.5 * sin(u.x * 23.0) * sin(u.x * 9.0 + 1.0); c = hair * (0.80 + 0.35 * k) * (1.0 - 0.25 * smoothstep(0.3, 0.5, abs(a)));
		float band = part == 14 ? smoothstep(0.16, 0.0, abs(u.y - 0.58 - 0.08 * k)) : smoothstep(0.12, 0.0, abs(u.y - 0.38 - 0.06 * k)); c = mix(c, hair * 1.7 + 0.10, band * 0.55); r = 0.6; s = 0.25;
	}
	else if (part == 6 || part == 10) {
		// 鏡框與鏡片：鏡片上緣映天空
		vec2 g = part == 6 ? vec2(u.x / 0.325, (u.y + 0.225) / 0.2875) : vec2(u.x / 0.2546, (u.y - 0.25) / 0.1625); vec2 b = vec2(1.0 - abs(g.x), min(g.y, 1.0 - g.y)); float nose = part == 6 ? smoothstep(0.17, 0.05, abs(g.x)) * smoothstep(0.42, 0.12, g.y) : 0.0;
		bool rim = b.x < 0.055 || b.y < 0.13 || nose > 0.5; c = rim ? vec3(0.025) : mix(vec3(0.05, 0.035, 0.03), vec3(0.24, 0.30, 0.36), smoothstep(0.35, 0.95, g.y + 0.12 * sin(g.x * 5.0))); r = rim ? 0.6 : 0.08; s = rim ? 0.3 : 0.8;
	}
	else if (part == 11 || part == 12) { c = vec3(0.05, 0.05, 0.055); r = 0.8; }
	else if (part == 13) { c = vec3(0.035, 0.03, 0.028); r = 0.6; }
	else if (part == 7) { c = vec3(0.75); r = 0.8; }
	else { if (!whip) discard; c = vec3(0.03); }
	if (dirt > 0.0 && part != 4 && part != 9 && part < 14) {
		vec2 q = UV * vec2(1.4, 1.0); float k = step(hash(floor(q * 13.0) + float(part)), dirt * 0.28) * splat(q * 13.0);
		k = max(k, step(hash(floor(q * 29.0) + 2.0), dirt * 0.28) * splat(q * 29.0)); c = mix(c, vec3(0.16, 0.10, 0.055), k * 0.8);
	}
	ALBEDO = c * mix(0.45, 1.0, COLOR.a); ROUGHNESS = r; SPECULAR = s;
	if (part == 9 || part == 4 || part >= 14) flat_light = c * (part >= 14 ? 0.14 : 0.40);      // 臉與頭髮壓低明暗對比，接近賽璐珞畫風
	EMISSION = flat_light + c * 0.18 * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
}
