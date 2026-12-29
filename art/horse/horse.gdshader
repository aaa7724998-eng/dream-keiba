shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;
// 卡通渲染：柔和的兩段明暗與毛皮光澤帶，另以 horse_outline.gdshader 描邊
// 分區存在頂點色 R：0 毛皮與蹄（以高度分界）2 鬃尾 3 眼 4 號碼布 5 皮具 6 鞍 7 鼻孔 8 金屬銜鐵
// G = 四肢與口鼻變深的程度，A = 預先算好的環境遮蔽，UV = 靜止姿勢的 (z, y)，UV2 = (x, 腿編號)
uniform vec3 coat : source_color = vec3(0.30, 0.13, 0.05);
uniform vec3 points : source_color = vec3(0.03, 0.02, 0.02);
uniform vec3 hair : source_color = vec3(0.03, 0.02, 0.02);
uniform vec3 cloth : source_color = vec3(0.95);
uniform float dark_points = 1.0;   // 0 = 栗毛（四肢不變深）
uniform int socks = 0;             // 位元：左前 右前 左後 右後
uniform int face_mark = 0;         // 0 無 1 流星 2 白鼻樑 3 星
uniform float gloss = 0.5;
uniform vec3 iris : source_color = vec3(0.17, 0.075, 0.03);
uniform float dirt : hint_range(0, 1) = 0.0;
uniform float sweat : hint_range(0, 1) = 0.0;   // 疲勞出汗：毛色變深、發亮，鞍邊與腿間起白沫
uniform float breath = 0.0;                      // 吸氣量 0 到 1，胸腹與鼻孔起伏
uniform vec3 dirt_color : source_color = vec3(0.30, 0.22, 0.14);
uniform int number = 1;
uniform sampler2D number_tex : source_color, filter_linear_mipmap, repeat_disable;
const vec3 LIGHT_GLINT = vec3(0.9, 0.92, 0.95);
varying flat int part; varying float v_ao; varying float v_gloss;
uniform bool bare = false;         // 卸下馬鞍、號碼布、肚帶與銜鐵，只留籠頭

void vertex() {
	part = int(COLOR.r * 25.5 + 0.5);
	if (bare && (part == 4 || part == 6 || part == 8 || part == 5 && COLOR.b < 0.5)) VERTEX = vec3(0.0, 1.0, 0.0);
	if (part == 0) {   // UV 為靜止姿勢的 (z, y)
		vec2 b = (UV - vec2(-0.12, 1.16)) / vec2(0.62, 0.36);
		VERTEX += NORMAL * 0.022 * breath * max(1.0 - dot(b, b), 0.0) * smoothstep(0.05, 0.2, abs(UV2.x));
	}
}

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float splat(vec2 p) {
	// 濺點：每格一滴，大小不一
	vec2 i = floor(p); vec2 o = vec2(hash(i), hash(i + 7.3)) * 0.5 + 0.25; float r = 0.12 + 0.30 * hash(i + 3.1);
	return 1.0 - smoothstep(r * 0.75, r, length(fract(p) - o));
}
void fragment() {
	vec3 c = coat; float r = 0.55; float s = 0.35; float ao = COLOR.a;
	if (part == 0) {
		float z = UV.x; float y = UV.y;
		c = mix(coat, points, COLOR.g * dark_points);
		c = mix(c, points, 0.35 * COLOR.g * (1.0 - dark_points));
		c *= 0.93 + 0.14 * noise(vec2(z, y) * 9.0);
		int leg = int(UV2.y + 0.5);
		if (y < 0.33 + 0.02 * sin(z * 60.0) && ((socks >> leg) & 1) == 1) c = vec3(0.78, 0.75, 0.70);
		float ax = abs(UV2.x);
		if (z > 1.08 && y > 1.36) {      // 頭部細節，座標：t 由頂到唇，n 朝臉的正面
			vec2 q = vec2(z - 1.13, y - 1.925); float t = (q.x * 0.6783 - q.y * 0.7348) / 0.6192; float n = q.x * 0.7348 + q.y * 0.6783;
			float px = 0.0012 + fwidth(n) * 0.7;
			float mouth = -0.061 + 0.10 * (1.0 - t) - 0.20 * max(0.87 - t, 0.0);                                          // 嘴線，嘴角略往下
			ao *= 1.0 - 0.75 * smoothstep(0.0035 + px, 0.0, abs(n - mouth)) * smoothstep(0.80, 0.83, t);
			ao *= 1.0 - 0.28 * smoothstep(0.030, 0.0, abs(n + 0.030 - 0.02 * (t - 0.4))) * smoothstep(0.36, 0.46, t) * smoothstep(0.80, 0.62, t) * smoothstep(0.02, 0.05, ax);      // 顴嵴下的凹面
			ao *= 1.0 - 0.13 * smoothstep(0.034, 0.0, abs(length(vec2((t - 0.23) * 0.62, n + 0.062)) - 0.088)) * step(n, -0.02);      // 腮幫的弧線
			c = mix(c, mix(points, vec3(0.16, 0.10, 0.09), 0.35), 0.75 * smoothstep(0.86, 0.98, t) * mix(0.55, 1.0, dark_points));       // 口鼻的裸皮
			if (y > 1.975) { float in_ear = smoothstep(0.002, 0.012, (z - 1.135) - (y - 1.955) * 0.276 - 0.004) * smoothstep(1.985, 2.01, y); c = mix(c, mix(coat, vec3(0.22, 0.13, 0.11), 0.5) * 0.45, in_ear * 0.85); }      // 耳內
		}
		if (face_mark > 0 && z > 1.17 && y + z > 3.05) {
			float w = face_mark == 1 ? 0.017 : (face_mark == 2 ? 0.036 : 0.030);
			float t = (z - 1.17) * 0.73 + (2.0 - y) * 0.68;
			if (face_mark == 3) w *= 1.0 - smoothstep(0.13, 0.20, t);
			if (ax < w && t > 0.09) c = vec3(0.78, 0.75, 0.70);
		}
		r = mix(0.72, 0.38, gloss);
		if (sweat > 0.0) {
			// 頸、肩、腹側先濕，再擴到臀部
			float n = noise(vec2(z * 7.0, y * 5.0)) * 0.6 + noise(vec2(z * 22.0, y * 13.0)) * 0.4;
			float zone = max(max(1.0 - length((vec2(z, y) - vec2(0.75, 1.45)) / vec2(0.55, 0.50)), 1.0 - length((vec2(z, y) - vec2(0.05, 1.05)) / vec2(0.70, 0.38))), 0.55 - length((vec2(z, y) - vec2(-0.65, 1.2)) / vec2(0.8, 0.7)));
			float m = smoothstep(0.0, 0.35, sweat * 1.05 - 0.55 + zone * 0.75 - n * 0.50) * smoothstep(0.55, 0.80, y);
			c *= mix(1.0, 0.66, m); r = mix(r, 0.30, m); s = mix(s, 0.55, m);
			// 白沫：號碼布前緣、韁繩摩擦的頸側
			float f = max(1.0 - length((vec2(z, y) - vec2(0.36, 1.22)) / vec2(0.07, 0.24)), 1.0 - length((vec2(z, y) - vec2(0.88, 1.52)) / vec2(0.20, 0.035)));
			f = smoothstep(0.30, 0.75, f * 0.7 + n * 0.75 - 0.32) * smoothstep(0.55, 1.0, sweat); c = mix(c, vec3(0.55, 0.52, 0.47), f * 0.45); r = mix(r, 0.8, f);
		}
		if (y < 0.078) { c = ((socks >> leg) & 1) == 1 ? vec3(0.30, 0.25, 0.19) : vec3(0.035, 0.03, 0.027); r = 0.6; }
	}
	else if (part == 2) { 
		float n = noise(vec2(UV.x * 26.0, UV.y * 2.2)) * 0.6 + noise(vec2(UV.x * 61.0, UV.y * 3.0 + 7.0)) * 0.4;      // 沿髮束方向的細絲
		c = hair * (0.75 + 0.8 * n) + vec3(0.030, 0.026, 0.034) * (0.4 + n); r = 0.62 - 0.20 * n; s = 0.25 + 0.3 * n; }
	else if (part == 3) { 
		// UV 為眼球座標：虹膜深棕、橫向瞳孔，眼角露一點眼白，上方固定一點天光
		vec2 e = UV / vec2(0.80, 0.62); float d = length(e); float pu = length((UV - vec2(0.0, 0.02)) / vec2(0.36, 0.20));
		c = mix(iris * (0.55 + 0.9 * smoothstep(0.35, -0.55, UV.y)), vec3(0.006, 0.004, 0.004), smoothstep(1.05, 0.85, pu)); c = mix(c, vec3(0.03, 0.015, 0.01), smoothstep(0.72, 0.92, d)); c = mix(c, vec3(0.34, 0.27, 0.24), smoothstep(1.0, 1.12, d));
		c *= 1.0 - 0.55 * smoothstep(0.10, 0.50, UV.y); r = 0.16; s = 0.12; }
	else if (part == 4) {
		c = cloth; r = 0.9;
		// 兩側都要正讀：左側 UV.y > 0.5
		bool left = UV.y > 0.5; vec2 q = vec2(left ? 1.0 - UV.x : UV.x, left ? (UV.y - 0.5) * 2.0 : (0.5 - UV.y) * 2.0);
		q = (q - vec2(0.18, 0.46)) / vec2(0.64, 0.46);
		if (q.x > 0.0 && q.x < 1.0 && q.y > 0.0 && q.y < 1.0) {
			int n = number - 1;
			c *= textureLod(number_tex, (vec2(float(n % 6), float(n / 6)) + vec2(0.04, 0.18) + q * vec2(0.92, 0.70)) / vec2(6.0, 3.0), 0.0).r;
		}
	} else if (part == 5) { c = vec3(0.045, 0.022, 0.012); r = 0.45; }
	else if (part == 6) { c = vec3(0.03, 0.022, 0.02); r = 0.4; }
	else if (part == 8) { c = vec3(0.50, 0.50, 0.52); r = 0.25; s = 0.9; }
	else { c = vec3(0.012, 0.009, 0.009); r = 0.8; }
	if (part != 3 && dirt > 0.0) {
		vec2 q = part == 4 ? UV * vec2(0.6, 1.2) : UV; float low = clamp(1.3 - UV.y * 0.6, 0.0, 1.0); if (part == 4) low = 0.5;
		float film = dirt * low * low * (0.35 + 0.65 * noise(q * 14.0));
		float spots = step(hash(floor(q * 26.0) + 1.7), dirt * (0.25 + 0.5 * low)) * splat(q * 26.0);
		spots = max(spots, step(hash(floor(q * 60.0) + 5.1), dirt * 0.4) * splat(q * 60.0) * 0.8);
		float k = clamp(film + (part == 2 ? 0.0 : spots * 0.85), 0.0, 0.92); c = mix(c, dirt_color, k); r = mix(r, 0.95, k);
	}
	ALBEDO = c * mix(0.62, 1.0, smoothstep(0.1, 0.9, ao)); ROUGHNESS = 1.0; v_ao = ao; v_gloss = part == 0 ? (1.0 - r) * 0.9 : (part == 2 ? 0.25 : (part == 8 ? 1.0 : (part >= 5 && part <= 6 ? 0.45 : 0.0)));
	if (part == 3) EMISSION = LIGHT_GLINT * smoothstep(0.115, 0.07, length((UV - vec2(0.16, 0.24)) * vec2(1.0, 1.3)));
}
void light() {
	float h = dot(NORMAL, LIGHT) * 0.5 + 0.5 - (1.0 - v_ao) * 0.10; float m = max(max(LIGHT_COLOR.r, LIGHT_COLOR.g), max(LIGHT_COLOR.b, 0.001)); vec3 hue = LIGHT_COLOR / m; float level = clamp(0.66 + 0.30 * m, 0.0, 1.05);
	float k = (0.80 * smoothstep(0.44, 0.54, h) + 0.20 * smoothstep(0.62, 0.90, h)) * mix(0.0, 1.0, smoothstep(0.30, 0.70, ATTENUATION)); vec3 tone = vec3(0.64, 0.57, 0.72);
	DIFFUSE_LIGHT += mix(tone * mix(vec3(1.0), hue, 0.5), hue * 1.30, k) * level;
	float s = dot(NORMAL, normalize(LIGHT + VIEW)); DIFFUSE_LIGHT += hue * (smoothstep(0.90, 0.94, s) * 0.35 + smoothstep(0.972, 0.982, s) * 0.45) * v_gloss * k;      // 毛皮的光澤帶
	DIFFUSE_LIGHT += hue * smoothstep(0.62, 0.72, 1.0 - dot(NORMAL, VIEW)) * smoothstep(0.42, 0.62, h) * 0.30;
}
