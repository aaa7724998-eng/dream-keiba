shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_disabled;
// 卡通渲染：兩段式明暗、暖色陰影，另以 jockey_outline.gdshader 描邊
// UV = (繞身角度 -1..1, 高度 0..1)；臉的 UV = 頭部正面座標，單位 10 cm；頭髮的 UV.y = 髮根到髮尾
#include "jockey_parts.gdshaderinc"
uniform vec3 silk : source_color = vec3(0.8, 0.1, 0.1);
uniform vec3 silk2 : source_color = vec3(0.95);
uniform vec3 cap : source_color = vec3(0.95);
uniform vec3 skin : source_color = vec3(0.96, 0.80, 0.70);
uniform vec3 hair : source_color = vec3(0.03, 0.022, 0.018);
uniform vec3 hair2 : source_color = vec3(0.10, 0.08, 0.07);      // 髮尾與內側的第二色
uniform vec3 iris : source_color = vec3(0.07, 0.22, 0.50);
uniform vec3 iris2 : source_color = vec3(0.30, 0.65, 0.90);      // 虹膜下半的第二色
uniform float brow = 0.5;         // 眉毛粗細 0 到 1
uniform float smile = 0.0;        // 嘴角上揚 0 到 1
uniform float grit = 0.0;         // 拚勁：眉心壓低、眼神收緊
uniform float pant = 0.0;         // 喘氣：張口、眉心上揚
uniform float blink = 0.0;        // 眨眼 0 到 1
uniform float tilt = 0.0;         // 眼尾 -1 下垂 1 上揚
uniform float sweat = 0.0;        // 臉上的汗珠
uniform int pattern = 0;          // 0 素 1 橫條 2 直條 3 圓點 4 一字 5 斜紋 6 菱格
uniform bool sleeve_stripe = false;
uniform bool whip = true;          // 落馬時鞭子脫手
#include "mud.gdshaderinc"
#include "haze.gdshaderinc"
varying flat int part; varying vec3 tone; varying float edge; varying float recv; varying float gloss; varying float under; varying float fair;
uniform sampler2D shade_tex : filter_linear_mipmap, repeat_disable;      // 臉的影形，見 tools/make_face_shade.py
varying vec3 head_x; varying vec3 head_y; varying vec3 head_z;      // 頭部的左右、上下、前方（視空間）
const vec3 GOLD = vec3(0.72, 0.46, 0.13); const vec3 INK = vec3(0.030, 0.026, 0.036);
void vertex() {
	part = int(COLOR.r * 25.5 + 0.5);
	if (part == 9) { mat3 m = mat3(MODELVIEW_MATRIX) * head_rot; head_x = m[0]; head_y = m[1]; head_z = m[2]; }
	VERTEX = place(VERTEX, part, UV, NORMAL, TANGENT, BINORMAL, COLOR.g, COLOR.b);
}
float line(float x, float half_w) { float w = fwidth(x) * 0.8 + 0.0001; return smoothstep(half_w + w, half_w - w, abs(x)); }
float band(float x, float a, float b) { float w = fwidth(x) * 0.8 + 0.0001; return smoothstep(a - w, a + w, x) * smoothstep(b + w, b - w, x); }
// 臉：p 單位公尺，x 為左右、y = 0 在鼻樑下緣
vec3 face(vec2 p, vec2 look) {      // look 為視線在臉上的偏移，讓虹膜有深度
	float ax = abs(p.x); float f = female; float w = 0.00022 + fwidth(p.y) * 0.75; vec3 c = skin; vec3 shade = skin * vec3(0.88, 0.62, 0.60);
	c = mix(c, skin * vec3(1.02, 0.66, 0.64), (0.16 + 0.22 * f) * smoothstep(1.0, 0.15, length((vec2(ax, p.y) - vec2(0.0465, -0.0125)) / vec2(0.0150, 0.0075))));                 // 腮紅
	c = mix(c, shade * vec3(0.90, 0.88, 0.88), 0.80 * smoothstep(1.0, 0.35, length((p - vec2(-0.0004, -0.0238)) / vec2(0.0030 + w, 0.0011 + w))));      // 鼻底一道短影
	c = mix(c, min(skin * 1.12, vec3(1.0)), 0.8 * smoothstep(1.0, 0.5, length((p - vec2(0.0008, -0.0170)) / vec2(0.0013 + w, 0.0022 + w))));      // 鼻尖的亮點
	// 眼睛
	float hw = mix(0.0218, 0.0226, f); vec2 ce = vec2(0.0428, 0.0105); float u = (ax - ce.x) / hw; float x2 = u * u;
	float ey = p.y - ce.y - (mix(0.0022, 0.0014, f) + 0.0022 * tilt) * u; float top = mix(0.0132, 0.0164, f) * pow(clamp(1.0 - pow(abs(u - 0.08) / 1.08, 2.7), 0.0, 1.0), 0.62); float bot = mix(0.0118, 0.0138, f) * pow(clamp(1.0 - pow(abs(u + 0.04) / 1.04, 2.4), 0.0, 1.0), 0.75);
	bot *= 1.0 - 0.34 * smile - 0.14 * grit; top *= 1.0 - 0.10 * smile - 0.20 * grit * smoothstep(0.9, -0.9, u) - 0.12 * pant; top = mix(top, -bot * 0.82, blink);
	float open = smoothstep(top + w, top - w, ey) * smoothstep(-bot - w, -bot + w, ey) * step(abs(u), 1.0);
	vec2 e = vec2(p.x - sign(p.x) * (ce.x - 0.0010), p.y - ce.y - 0.0004) + look * 0.0030; vec2 is = vec2(mix(0.0136, 0.0148, f), mix(0.0144, 0.0164, f)); float d = length(e / is); float aw = w / is.x; float ang = atan(e.y, abs(e.x) + 0.0001); float v = clamp(e.y / is.y * 0.5 + 0.5, 0.0, 1.0);
	vec3 deep = iris * vec3(0.22, 0.20, 0.34) + vec3(0.006, 0.004, 0.012); vec3 lit = min(iris2 * 1.25 + vec3(0.04), vec3(0.97));
	vec3 ir = mix(iris * 1.25, deep, smoothstep(0.42, 0.80, v)); ir = mix(ir, lit, smoothstep(0.56, 0.16, v) * 0.92);                             // 上深下亮
	ir = mix(ir, deep, 0.85 * smoothstep(0.86 - aw, 0.93, d)); ir = mix(ir, deep * 0.7, smoothstep(1.0 + aw * 2.0, 1.0 - aw * 2.0, length((e - vec2(0.0, 0.0010)) / (is * vec2(0.34, 0.38)))));      // 外圈與直橢圓瞳孔
	ir = mix(ir, min(lit * 1.25 + 0.08, vec3(1.0)), 0.75 * smoothstep(0.10, 0.0, abs(length((e - vec2(0.0, 0.0012)) / (is * vec2(0.70, 0.74))) - 0.92)) * smoothstep(0.32, 0.12, v));                         // 下緣的反光弧
	ir = mix(ir, lit, 0.55 * smoothstep(0.40, 0.55, d) * smoothstep(0.90, 0.80, d) * smoothstep(0.55, 0.25, v) * smoothstep(0.2, 0.6, sin(ang * 17.0)));      // 虹膜的放射紋
	vec3 white = mix(vec3(0.93, 0.92, 0.94), vec3(0.60, 0.56, 0.68), smoothstep(top - 0.0062, top - 0.0020, ey)); vec3 eye = mix(white, ir, smoothstep(1.0 + aw, 1.0 - aw, d)); eye *= mix(1.0, 0.62, smoothstep(top - 0.0045, top - 0.0005, ey) * step(d, 1.0));
	eye = mix(eye, vec3(1.0), smoothstep(1.0 + w * 280.0, 1.0 - w * 280.0, length((e - look * 0.0030 - vec2(-0.0054, 0.0064)) / vec2(0.0041, 0.0048)))); eye = mix(eye, vec3(1.0), 0.85 * smoothstep(1.0 + w * 450.0, 1.0 - w * 450.0, length((e - look * 0.0030 - vec2(0.0058, -0.0066)) / vec2(0.0018, 0.0020))));
	c = mix(c, eye, open);
	vec3 lash = mix(vec3(0.030, 0.014, 0.022), hair * 0.30, 0.45); float outer = smoothstep(-0.7, 0.95, u); float lid = ey - top;
	float th = mix(0.0024, mix(0.0046, 0.0058, f), outer) * (1.0 - 0.75 * smoothstep(0.80, 1.0, u)); c = mix(c, lash, smoothstep(th + w, th - w, lid) * smoothstep(-0.0007 - w, -0.0007 + w, lid) * step(abs(u), 1.0));                      // 上睫毛：往外漸粗
	float run = (u - 0.70) / 0.62; float fy = ey - mix(0.0132, 0.0164, f) * 0.66 + 0.0058 * run - 0.0072 * run * run; c = mix(c, lash, smoothstep(w, -w, abs(fy) - 0.0022 * sqrt(clamp(1.0 - run, 0.0, 1.0)) * smoothstep(-0.1, 0.25, run)) * step(0.0, run) * step(run, 1.0));      // 眼尾上揚
	c = mix(c, mix(shade, lash, 0.55), 0.80 * smoothstep(0.0005 + w, 0.0, abs(ey + bot)) * band(u, 0.05, 0.96));                                  // 下眼線只畫外半段
	c = mix(c, shade * vec3(0.80, 0.62, 0.62), 0.85 * smoothstep(0.00045 + w, 0.0, abs(lid - th - 0.0022 - 0.0008 * outer)) * band(u, -0.72, 0.86));       // 雙眼皮
	// 眉：細長，內粗外細
	float bx = (ax - 0.0425) / 0.0200; float by = p.y - mix(0.0345, 0.0385, f) - mix(0.0032, 0.0006, f) * bx + 0.0022 * bx * bx - 0.0034 * bx * grit + 0.0036 * grit + 0.0036 * bx * pant * (1.0 - grit) - 0.0010 * smile; float bh = mix(0.0009, 0.0015, brow) * mix(1.15, 0.75, f) * smoothstep(1.02, -0.3, bx); c = mix(c, mix(hair * 0.55, lash, 0.3), smoothstep(bh + w, bh - w, abs(by)) * step(abs(bx), 1.0));
	// 嘴：平時一條短弧，笑時嘴角上揚並微張
	float lw = mix(mix(0.0112, 0.0095, f), 0.0140, smile) - 0.0018 * pant * (1.0 - smile); float mx = clamp(ax / lw, 0.0, 1.0); float my = -0.0525 + mix(0.0003 - 0.0016 * grit, 0.0036, smile) * mx * mx; float dy = p.y - my; float gape = max(0.0074 * smoothstep(0.55, 1.0, smile), 0.0062 * pant) * pow(1.0 - mx * mx, 0.6);
	c = mix(c, mix(vec3(0.34, 0.06, 0.08), vec3(0.86, 0.36, 0.36), smoothstep(-0.0034, -0.0044, dy)), smoothstep(-gape - w, -gape + w, dy) * step(dy, 0.0) * step(ax, lw) * step(0.0004, gape)); c = mix(c, vec3(0.96), step(0.0016, gape) * smoothstep(-0.0016 - w, -0.0016 + w, dy) * step(dy, 0.0) * step(mx, 0.82));
	c = mix(c, skin * vec3(0.95, 0.52, 0.52), 0.55 * smoothstep(1.0, 0.3, length(vec2(p.x / 0.0045, (dy + 0.0032 + gape) / 0.0014))) * mix(0.35, 1.0, f));      // 下唇一抹
	c = mix(c, vec3(0.30, 0.08, 0.09), 0.95 * smoothstep(0.00045 + w, 0.0, abs(dy)) * smoothstep(1.0, 0.80, ax / lw));
	if (sweat > 0.01) for (int i = 0; i < 4; i++) {      // 汗珠：上尖下圓，左上一點反光
		vec2 o = p - (i == 0 ? vec2(0.0610, -0.0180) : (i == 1 ? vec2(-0.0560, -0.0330) : (i == 2 ? vec2(-0.0640, 0.0020) : vec2(0.0400, -0.0480)))); float sz = step(float(i) * 0.24, sweat) * (i == 1 ? 1.15 : 0.9);
		float r = length(vec2(o.x * (1.0 + smoothstep(-0.001, 0.0055, o.y) * 2.2), o.y * 0.72)) / (0.0024 * max(sz, 0.001)); if (sz > 0.0) { c = mix(c, mix(skin * vec3(0.80, 0.72, 0.80), vec3(1.0), smoothstep(-0.0020, 0.0016, -o.y + o.x * 0.5)), 0.85 * smoothstep(1.15, 0.95, r)); }
	}
	return c;
}
float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }
void fragment() {
	vec3 c; vec2 u = UV; tone = vec3(0.60, 0.56, 0.72); edge = 0.035; recv = 1.0; gloss = 0.0; under = 0.0; float glow = 0.0; bool skin_like = false;
	if (part == 0) {
		float m = 0.0;
		if (pattern == 1) m = step(0.5, fract(u.y * 3.5));
		else if (pattern == 2) m = step(0.5, fract(u.x * 5.0 + 0.25));
		else if (pattern == 3) { vec2 g = vec2(u.x * 6.0, u.y * 6.0); g.x += 0.5 * mod(floor(g.y), 2.0); m = step(length(fract(g) - 0.5), 0.27); }
		else if (pattern == 4) m = step(abs(u.y - 0.55), 0.13);
		else if (pattern == 5) m = step(0.5, fract(u.x * 2.0 + u.y * 2.0));
		else if (pattern == 6) { vec2 g = abs(fract(vec2(u.x * 4.0, u.y * 2.5)) - 0.5); m = step(g.x + g.y, 0.4); }
		c = mix(silk, silk2, m); gloss = 0.25;
		float front = step(abs(u.x), 0.5); c = mix(c, GOLD, line(u.x, 0.016) * front * band(u.y, 0.13, 0.96)); c = mix(c, silk * 0.45, line(u.x, 0.007) * front * band(u.y, 0.13, 0.96));      // 前襟滾邊
		vec2 b = vec2((abs(u.x) - 0.052) * 1.15, (fract(u.y * 6.0) - 0.5) / 6.0); c = mix(c, GOLD * 1.15, smoothstep(0.021, 0.016, length(b)) * front * band(u.y, 0.17, 0.80));                 // 雙排釦
	} else if (part == 1) {
		c = mix(silk, silk2, sleeve_stripe ? step(0.5, fract(u.y * 4.0)) : 0.0); gloss = 0.25;
	}
	else if (part == 2) {
		c = vec3(0.86, 0.85, 0.86); c = mix(c, vec3(0.60, 0.58, 0.66), line(abs(u.x) - 0.5, 0.012) * 0.0);
	}
	else if (part == 3) { c = INK; gloss = 0.7; if (u.y < 0.105) c = vec3(0.24, 0.105, 0.045); c = mix(c, GOLD, band(u.y, 0.102, 0.135)); if (u.y > 0.985) c = INK * 0.6; }      // 靴口皮革反摺
	else if (part == 4) { c = skin; skin_like = true; under = 1.0; }      // 頸部在下巴的影子裡
	else if (part == 5) {
		c = cap; gloss = 0.6; float f = abs(fract(u.x * 3.0 + 0.5) - 0.5) / 3.0 * cos(min(u.y * 1.6, 1.5)); float w = fwidth(u.x) + 0.0001;      // 六片帽布的接縫
		if (u.y < 0.93) c *= 1.0 - 0.35 * smoothstep(0.005 + w, 0.002, f) * smoothstep(0.05, 0.01, w);
	}
	else if (part == 9) { vec2 ux = dFdx(UV), uy = dFdy(UV); float det = ux.x * uy.y - uy.x * ux.y; vec3 up = (dFdy(VERTEX) * ux.x - dFdx(VERTEX) * uy.x) * sign(det); vec3 bn = BINORMAL * (dot(BINORMAL, up) < 0.0 ? -1.0 : 1.0);
		c = face(u * 0.1, vec2(dot(VIEW, TANGENT), dot(VIEW, bn))); skin_like = true; recv = 0.0; edge = 0.02; }
	else if (part == 6 || part == 10) {      // 鏡框與鏡片：斜向的兩道反光
		vec2 g = vec2(u.x / (part == 6 ? 0.325 : 0.2356), u.y); vec2 b = vec2(1.0 - abs(g.x), min(g.y, 1.0 - g.y)); bool rim = b.x < 0.07 || b.y < 0.13; float s = g.x + g.y * 0.35;
		c = rim ? INK * 1.5 : mix(vec3(0.10, 0.13, 0.22), vec3(0.34, 0.52, 0.72), smoothstep(0.1, 0.9, g.y)); if (!rim) c = mix(c, vec3(0.85, 0.93, 1.0), 0.75 * max(band(s, -0.42, -0.20), band(s, -0.12, -0.05)));
	}
	else if (part == 11 || part == 12) c = INK * 1.8;
	else if (part == 7) { c = vec3(0.88, 0.87, 0.88); }
	else if (part >= 13 && part <= 15 || part == 22) {      // 頭髮：髮根深、髮尾略亮，一道鋸齒狀的光圈
		float b = fract((u.x + 0.5) / 1.7) * 1.7 - 0.5; float n = hash(vec2(floor((u.x + 0.5) / 1.7), 3.0)); c = mix(hair * mix(0.86, 1.08, u.y), hair2, smoothstep(0.35, 1.05, u.y) * 0.85); tone = vec3(0.60, 0.50, 0.68);      // b 為髮束橫向 -0.5 到 0.5
		c *= 1.0 - 0.30 * (line(b - 0.17 - 0.10 * n, 0.012 * (1.0 - u.y)) + line(b + 0.22 - 0.08 * n, 0.010 * (1.0 - u.y))) * smoothstep(0.10, 0.30, u.y);
		// 條狀鋸齒光環：每束切成幾條，各條長短不一、上下錯開
		float at = part == 15 ? 0.22 : (part == 13 ? 0.50 : 0.40); float q = (b + 0.5) * 6.0; float h1 = hash(vec2(floor(q), n * 40.0)); float h2 = hash(vec2(floor(q) + 9.0, n * 40.0)); float tri = 1.0 - abs(fract(q) * 2.0 - 1.0);
		float hi = band(u.y, at - 0.030 - 0.060 * h1 * tri, at + 0.035 + 0.075 * h2 * tri) ; c = mix(c, min(c * 1.45 + vec3(0.055, 0.052, 0.065), vec3(1.0)), hi * 0.80); edge = 0.03;
	}
	else if (part == 16) { c = mix(vec3(0.90), GOLD, band(u.y, 0.80, 1.1)); }
	else if (part == 23) { c = mix(silk * 0.52, silk2, 0.0); c = mix(c, GOLD, max(band(u.y, 0.90, 0.955), max(band(abs(u.x), 0.955, 0.985), step(0.16, u.y) * max(band(abs(abs(u.x) - 0.522), 0.012, 0.034), band(abs(u.x), 0.018, 0.040))))); if (!FRONT_FACING) c = silk * 0.95; }      // 外套下擺，內裡為副色
	else if (part == 24) { c = silk * 0.42; c = mix(c, GOLD, max(band(u.y, 0.86, 1.2), max(band(abs(u.x), 0.90, 1.2), line(u.y - 0.45, 0.03)))); gloss = 0.4; }      // 肩章
	else if (part == 25) { c = INK * 1.5; gloss = 0.5; c = mix(c, GOLD, max(band(u.y, 0.80, 0.95), band(u.y, 0.05, 0.18))); if (abs(u.x) < 0.085) c = mix(GOLD, INK, band(abs(u.x), -0.1, 0.050) * band(u.y, 0.28, 0.72)); }
	else if (part == 21) { c = mix(silk * 0.42, GOLD, band(u.y, 0.72, 1.1)); }
	else if (part == 17) { c = GOLD; gloss = 1.0; }
	else if (part == 18) { c = silk; c = mix(c, GOLD, band(abs(fract(u.x) - 0.5) * 2.0, 0.80, 1.1) * 0.0); gloss = 0.3; }
	else if (part == 19) { c = vec3(0.93, 0.92, 0.94); tone = vec3(0.70, 0.68, 0.84); c = mix(c, vec3(0.62, 0.58, 0.74), max(line(u.x - 0.26 - 0.10 * u.y, 0.020), line(u.x - 0.74 + 0.10 * u.y, 0.020)) * band(u.y, 0.10, 0.86)); c = mix(c, GOLD, band(u.y, 0.90, 0.95)); }
	else if (part == 20) { float r = length(u); c = r > 0.74 ? GOLD : mix(iris * 0.7, min(iris * 2.6 + 0.12, vec3(1.0)), smoothstep(0.3, -0.5, u.y + u.x * 0.4)); if (length(u - vec2(-0.22, 0.26)) < 0.17) c = vec3(1.0); glow = 0.10; }
	else { if (!whip) discard; c = INK; }
	fair = float(skin_like); if (skin_like) tone = vec3(0.94, 0.70, 0.69);
	if (dirt > 0.0 && (part <= 3 || part == 5 || part == 6 || part == 7 || part == 19 || part == 23 || part == 25)) {      // 各部位的 UV 換算成公尺；正面比背面髒
		vec2 q = part == 0 ? u * vec2(0.27, 0.47) : (part == 1 ? u * vec2(0.11, 0.47) : (part == 2 ? u * vec2(0.19, 1.0) : (part == 3 ? u * vec2(0.14, 0.40) : (part == 5 ? u * vec2(0.33, 0.17) : (part == 23 ? u * vec2(0.30, 0.20) : u * 0.10)))));
		float front = part == 0 || part == 5 ? mix(0.34, 0.66, smoothstep(0.75, 0.25, abs(u.x))) : (part == 2 ? mix(0.62, 0.30, smoothstep(0.45, 0.85, u.y)) : (part == 3 ? 0.62 : (part == 1 ? 0.48 : 0.30)));
		vec4 m = mud(q.yx * vec2(-1.0, 1.0) + float(part) * vec2(0.37, 0.61), dirt * front); float film = part == 3 || part == 2 ? mud_film(q, dirt * (part == 3 ? 0.55 * smoothstep(0.3, 1.0, u.y) : 0.36 * smoothstep(0.8, 0.4, u.y))) * 0.6 : 0.0;
		vec3 under_c = c; c = mix(c, on_dark(soil * 1.12, under_c), film); c = mix(c, on_dark(m.rgb, under_c), m.a * 0.96); gloss *= 1.0 - max(film, m.a) * (1.0 - soil_wet * 0.6);
	}
	ALBEDO = c; ROUGHNESS = 1.0; edge += 0.0; gloss *= 1.0;
	tone *= part == 9 ? 1.0 : mix(0.80, 1.0, smoothstep(0.25, 0.6, COLOR.a));      // 深縫處再暗一階
	EMISSION = c * glow;
	haze = 1.0 - exp(-length(VERTEX) * fog_d); FOG = vec4(0.0);
}
// 臉的明暗不看法線，依光線相對頭部的方向取手繪影形。回傳 0 影 1 光
float face_light(vec2 p, vec3 l) {
	vec3 d = vec3(dot(l, normalize(head_x)), dot(l, normalize(head_y)), dot(l, normalize(head_z))); float flat_l = length(d.xz); float a = atan(abs(d.x), d.z) / PI * smoothstep(0.10, 0.45, flat_l);      // 光在頭頂正上方時左右不明確，視為正面光
	float lod = clamp(log2(max(fwidth(p.y), 0.00001) * 256.0 / 0.17), 0.0, 4.0); float w = 0.007 + 0.006 * exp2(lod);
	vec2 q = vec2(0.085 + p.x * (d.x < 0.0 ? -1.0 : 1.0), 0.080 - p.y) / 0.17; float k = smoothstep(-w, w, textureLod(shade_tex, q, lod).r - a);
	vec2 e = vec2(0.085 + p.x + 0.0035 * d.x, 0.080 - p.y) / 0.17; k *= smoothstep(-w, w, textureLod(shade_tex, e, lod).g - max(d.y, 0.0) / 1.2);
	float fringe = 0.0500 - 0.0085 * max(d.y, 0.0) + 0.0035 * sin((p.x + 0.012 * d.x) * 190.0); return k * (1.0 - 0.85 * smoothstep(-0.0010, 0.0010, p.y - fringe));      // 瀏海落在額頭的影子，光越高越長
}
void light() {
	float h = dot(NORMAL, LIGHT) * 0.5 + 0.5; float m = max(max(LIGHT_COLOR.r, LIGHT_COLOR.g), max(LIGHT_COLOR.b, 0.001)); vec3 hue = mix(LIGHT_COLOR / m, vec3(1.0), 0.55 * fair); float level = clamp(0.66 + 0.30 * m, 0.0, 1.05) * (1.0 + 0.06 * fair);      // 膚色少受光色影響，才不會發黃
	float k = smoothstep(0.50 - edge, 0.50 + edge, h) * mix(1.0, smoothstep(0.35, 0.65, ATTENUATION), recv) * (1.0 - under);
	vec3 dark = tone;
	if (part == 9) {
		vec2 p = UV * 0.1; k = face_light(p, LIGHT); float eye = smoothstep(1.05, 0.90, length((vec2(abs(p.x), p.y) - vec2(0.0428, 0.0108)) / vec2(0.0215, 0.0150)));
		dark = mix(tone, vec3(0.95, 0.90, 0.96), eye * 0.65); dark = mix(dark, vec3(1.0, 0.80, 0.74), 4.0 * k * (1.0 - k) * 0.6);      // 眼睛在影子裡仍清亮；明暗交界帶一點暖色
	}
	DIFFUSE_LIGHT += mix(dark * mix(vec3(1.0), hue, 0.5), hue, k) * level;
	vec3 hv = normalize(LIGHT + VIEW); float s = smoothstep(0.955, 0.975, dot(NORMAL, hv)) * gloss * k; DIFFUSE_LIGHT += hue * s * 0.9;      // 硬邊高光
	float rim = smoothstep(0.62, 0.70, 1.0 - dot(NORMAL, VIEW)) * smoothstep(0.45, 0.65, h) * (part == 9 ? 0.0 : 1.0); DIFFUSE_LIGHT += hue * rim * 0.28;
	DIFFUSE_LIGHT *= 1.0 - haze; SPECULAR_LIGHT += fog_col * haze;
}
