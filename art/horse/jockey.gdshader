shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// 分區：0 身 1 袖 2 褲 3 靴 4 膚 5 帽 6 護目鏡（戴上）7 手套 8 鞭 9 臉 10 護目鏡（推到帽上）11、12 鬆緊帶 13 下巴帶
// UV = (繞身角度 -1..1, 高度 0..1)；臉的 UV = 頭部正面座標，單位 10 cm
uniform vec3 silk : source_color = vec3(0.8, 0.1, 0.1);
uniform vec3 silk2 : source_color = vec3(0.95);
uniform vec3 cap : source_color = vec3(0.95);
uniform vec3 skin : source_color = vec3(0.78, 0.55, 0.42);
uniform vec3 hair : source_color = vec3(0.03, 0.022, 0.018);
uniform vec3 iris : source_color = vec3(0.10, 0.05, 0.025);
uniform float brow = 0.5;         // 眉毛粗細 0 到 1
uniform float stubble = 0.0;      // 鬍渣 0 到 1
uniform float smile = 0.0;        // 嘴角上揚 0 到 1
uniform bool goggles = true;      // 護目鏡：戴上或推到帽上
uniform int pattern = 0;          // 0 素 1 橫條 2 直條 3 圓點 4 一字 5 斜紋 6 菱格
uniform bool sleeve_stripe = false;
uniform bool whip = true;          // 落馬時鞭子脫手
uniform float dirt : hint_range(0, 1) = 0.0;
varying flat int part;
void vertex() {
	part = int(COLOR.r * 25.5 + 0.5);
	if ((part == 6 || part == 11) && !goggles || (part == 10 || part == 12) && goggles) VERTEX = vec3(0.0, 1.0, 0.0);      // 收成一點，不畫
}
// 臉：p 單位公尺，x 為左右、y = 0 在鼻樑下緣
vec3 face(vec2 p, inout float r, inout float s) {
	float ax = abs(p.x); float w = 0.0004 + fwidth(p.y) * 0.7; vec3 c = skin;
	c *= 1.0 - 0.16 * smoothstep(0.020, 0.0, length((vec2(ax, p.y) - vec2(0.030, 0.020)) * vec2(0.8, 1.4)));                                   // 眼窩
	c = mix(c, c * vec3(1.06, 0.80, 0.76), 0.22 * smoothstep(0.026, 0.0, length(vec2(ax, p.y) - vec2(0.040, -0.014))) + 0.22 * smoothstep(0.012, 0.0, length(p - vec2(0.0, -0.010))));      // 臉頰與鼻頭的血色
	c = mix(c, mix(skin, hair, 0.45), stubble * 0.55 * smoothstep(-0.028, -0.040, p.y + 0.25 * max(0.045 - ax, 0.0) * 0.6));                    // 鬍渣
	c = mix(c, hair, 0.85 * smoothstep(0.0625, 0.068, ax) * smoothstep(-0.012, 0.004, p.y));                                                    // 鬢角
	c *= 1.0 - 0.6 * smoothstep(0.0034, 0.0016, length((vec2(ax, p.y) - vec2(0.0068, -0.0165)) * vec2(0.8, 1.3)));                              // 鼻孔
	// 嘴
	float corner = smoothstep(0.004, 0.026, ax); float my = -0.0455 + 0.006 * corner * smile - 0.0012 * corner; float lw = 0.0245 + 0.004 * smile; float q = clamp(1.0 - (ax * ax) / (lw * lw), 0.0, 1.0);
	float up = 0.0058 * sqrt(q) * (1.0 - 0.18 * smoothstep(0.006, 0.0, ax)); float lo = 0.0072 * sqrt(q); float dy = p.y - my;
	float lips = smoothstep(up + w, up - w, dy) * smoothstep(-lo - w, -lo + w, dy) * step(ax, lw); c = mix(c, skin * (dy > 0.0 ? vec3(0.70, 0.44, 0.42) : vec3(0.84, 0.54, 0.50)), lips * 0.8);
	c = mix(c, skin * 0.16, 0.85 * smoothstep(0.0009 + w, 0.0, abs(dy)) * smoothstep(lw + 0.002, lw - 0.003, ax)); r = mix(r, 0.42, lips);
	// 眼：眼白、虹膜、瞳孔、上眼線與眼皮摺
	vec2 e = vec2(ax - 0.0305, p.y - 0.0165 - 0.05 * (ax - 0.0305)); float hx = clamp(1.0 - pow(abs(e.x) / 0.0140, 2.0), 0.0, 1.0); float top = 0.0060 * pow(hx, 0.6); float bot = 0.0042 * pow(hx, 0.75);
	float open = smoothstep(top + w, top - w, e.y) * smoothstep(-bot - w, -bot + w, e.y) * step(abs(e.x), 0.0140); float d = length(e - vec2(0.0, 0.0008));
	vec3 ey = mix(vec3(0.70, 0.68, 0.66), iris, smoothstep(0.0056 + w, 0.0056 - w, d)); ey = mix(ey, vec3(0.008), smoothstep(0.0027 + w, 0.0027 - w, d)); ey *= 1.0 - 0.45 * smoothstep(top - 0.004, top, e.y);
	ey = mix(ey, vec3(1.0), smoothstep(0.0013 + w, 0.0013 - w * 0.5, length(vec2(p.x - sign(p.x) * 0.0305, e.y) - vec2(0.0017, 0.0030)))); c = mix(c, ey, open); r = mix(r, 0.12, open);
	c = mix(c, vec3(0.025, 0.016, 0.014), 0.9 * smoothstep(0.0011 * (0.25 + 0.75 * sqrt(hx)) + w, 0.0, abs(e.y - top - 0.0003)) * smoothstep(0.0142, 0.0134, abs(e.x))); c *= 1.0 - 0.30 * smoothstep(0.0010 + w, 0.0, abs(e.y - top - 0.0034)) * smoothstep(0.0150, 0.0110, abs(e.x));
	// 眉
	float bx = (ax - 0.032) / 0.0185; float by = p.y - 0.0315 - 0.0030 * (1.0 - bx * bx) + 0.0015 * bx; float bh = mix(0.0014, 0.0034, brow) * (1.0 - 0.55 * smoothstep(-0.4, 1.0, bx)); c = mix(c, hair, 0.88 * smoothstep(bh + w, bh - w, abs(by)) * smoothstep(1.03, 0.92, abs(bx)));
	return c;
}
float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }
float splat(vec2 p) {
	// 濺點：每格一滴，大小不一
	vec2 i = floor(p); vec2 o = vec2(hash(i), hash(i + 7.3)) * 0.5 + 0.25; float r = 0.12 + 0.30 * hash(i + 3.1);
	return 1.0 - smoothstep(r * 0.75, r, length(fract(p) - o));
}
void fragment() {
	vec3 c; float r = 0.6; float s = 0.3; vec2 u = UV;
	if (part == 0) {
		float m = 0.0;
		if (pattern == 1) m = step(0.5, fract(u.y * 3.5));
		else if (pattern == 2) m = step(0.5, fract(u.x * 5.0 + 0.25));
		else if (pattern == 3) { vec2 g = vec2(u.x * 6.0, u.y * 6.0); g.x += 0.5 * mod(floor(g.y), 2.0); m = step(length(fract(g) - 0.5), 0.27); }
		else if (pattern == 4) m = step(abs(u.y - 0.55), 0.13);
		else if (pattern == 5) m = step(0.5, fract(u.x * 2.0 + u.y * 2.0));
		else if (pattern == 6) { vec2 g = abs(fract(vec2(u.x * 4.0, u.y * 2.5)) - 0.5); m = step(g.x + g.y, 0.4); }
		c = mix(silk, silk2, m); r = 0.42; s = 0.45;
		if (u.y > 1.0) { c = skin; r = 0.6; s = 0.3; }
		if (u.y < 0.02) { c = vec3(0.82, 0.82, 0.80); r = 0.7; s = 0.3; }
	} else if (part == 1) { c = mix(silk, silk2, sleeve_stripe ? step(0.5, fract(u.y * 4.0)) : 0.0); r = 0.42; s = 0.45; }
	else if (part == 2) {
		c = vec3(0.82, 0.82, 0.80); r = 0.7;
		if (u.y < -1.20) { c = vec3(0.03, 0.026, 0.024); r = 0.3; s = 0.6; }
	}
	else if (part == 3) { c = vec3(0.03, 0.026, 0.024); r = 0.3; s = 0.6; }
	else if (part == 4) c = skin;
	else if (part == 5) {
		c = cap; r = 0.32; s = 0.5; float f = abs(fract(u.x * 3.0 + 0.5) - 0.5) / 3.0 * cos(min(u.y * 1.6, 1.5)); float w = fwidth(u.x) + 0.0001;      // 六片帽布的接縫
		if (u.y < 0.93 && u.y > 0.15) c *= 1.0 - 0.30 * smoothstep(0.006 + w, 0.002, f) * smoothstep(0.05, 0.01, w);
	}
	else if (part == 9) { r = 0.6; s = 0.3; c = face(u * 0.1, r, s); }
	else if (part == 6 || part == 10) {
		// 鏡框與鏡片：鏡片上緣映天空
		vec2 g = part == 6 ? vec2(u.x / 0.325, (u.y + 0.0906) / 0.1625) : vec2(u.x / 0.2546, (u.y - 0.25) / 0.1625); vec2 b = vec2(1.0 - abs(g.x), min(g.y, 1.0 - g.y)); float nose = part == 6 ? smoothstep(0.17, 0.05, abs(g.x)) * smoothstep(0.42, 0.12, g.y) : 0.0;
		bool rim = b.x < 0.055 || b.y < 0.13 || nose > 0.5; c = rim ? vec3(0.025) : mix(vec3(0.05, 0.035, 0.03), vec3(0.24, 0.30, 0.36), smoothstep(0.35, 0.95, g.y + 0.12 * sin(g.x * 5.0))); r = rim ? 0.6 : 0.08; s = rim ? 0.3 : 0.8;
	}
	else if (part == 11 || part == 12) { c = vec3(0.05, 0.05, 0.055); r = 0.8; }
	else if (part == 13) { c = vec3(0.035, 0.03, 0.028); r = 0.6; }
	else if (part == 7) { c = vec3(0.75); r = 0.8; }
	else { if (!whip) discard; c = vec3(0.03); }
	if (dirt > 0.0 && part != 9 || dirt > 0.35) {
		vec2 q = UV * vec2(1.4, 1.0); float k = step(hash(floor(q * 13.0) + float(part)), dirt * 0.28) * splat(q * 13.0);
		k = max(k, step(hash(floor(q * 29.0) + 2.0), dirt * 0.28) * splat(q * 29.0)); c = mix(c, vec3(0.16, 0.10, 0.055), k * 0.8);
	}
	ALBEDO = c * mix(0.45, 1.0, COLOR.a); ROUGHNESS = r; SPECULAR = s;
	EMISSION = c * 0.18 * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
}
