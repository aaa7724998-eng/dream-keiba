shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// 分區存在頂點色 R：0 毛皮與蹄（以高度分界）2 鬃尾 3 眼 4 號碼布 5 皮具 6 鞍 7 鼻孔
// G = 四肢與口鼻變深的程度，A = 預先算好的環境遮蔽，UV = 靜止姿勢的 (z, y)，UV2 = (x, 腿編號)
uniform vec3 coat : source_color = vec3(0.30, 0.13, 0.05);
uniform vec3 points : source_color = vec3(0.03, 0.02, 0.02);
uniform vec3 hair : source_color = vec3(0.03, 0.02, 0.02);
uniform vec3 cloth : source_color = vec3(0.95);
uniform float dark_points = 1.0;   // 0 = 栗毛（四肢不變深）
uniform int socks = 0;             // 位元：左前 右前 左後 右後
uniform int face_mark = 0;         // 0 無 1 流星 2 白鼻樑 3 星
uniform float gloss = 0.5;
uniform float dirt : hint_range(0, 1) = 0.0;
uniform vec3 dirt_color : source_color = vec3(0.30, 0.22, 0.14);
uniform int number = 1;
uniform sampler2D number_tex : source_color, filter_linear_mipmap, repeat_disable;
varying flat int part;

void vertex() { part = int(COLOR.r * 25.5 + 0.5); }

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
		if (face_mark > 0 && z > 1.17 && y + z > 3.05) {
			float w = face_mark == 1 ? 0.017 : (face_mark == 2 ? 0.036 : 0.030);
			float t = (z - 1.17) * 0.73 + (2.0 - y) * 0.68;
			if (face_mark == 3) w *= 1.0 - smoothstep(0.13, 0.20, t);
			if (ax < w && t > 0.09) c = vec3(0.78, 0.75, 0.70);
		}
		r = mix(0.72, 0.38, gloss);
		if (y < 0.078) { c = ((socks >> leg) & 1) == 1 ? vec3(0.30, 0.25, 0.19) : vec3(0.035, 0.03, 0.027); r = 0.6; }
	}
	else if (part == 2) { c = hair * (0.8 + 0.5 * noise(vec2(UV.x * 24.0, UV.y * 2.0))); r = 0.6; }
	else if (part == 3) { c = vec3(0.012, 0.007, 0.005); r = 0.08; s = 0.7; }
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
	else { c = vec3(0.012, 0.009, 0.009); r = 0.8; }
	if (part != 3 && dirt > 0.0) {
		vec2 q = part == 4 ? UV * vec2(0.6, 1.2) : UV; float low = clamp(1.3 - UV.y * 0.6, 0.0, 1.0); if (part == 4) low = 0.5;
		float film = dirt * low * low * (0.35 + 0.65 * noise(q * 14.0));
		float spots = step(hash(floor(q * 26.0) + 1.7), dirt * (0.25 + 0.5 * low)) * splat(q * 26.0);
		spots = max(spots, step(hash(floor(q * 60.0) + 5.1), dirt * 0.4) * splat(q * 60.0) * 0.8);
		float k = clamp(film + spots * 0.85, 0.0, 0.92); c = mix(c, dirt_color, k); r = mix(r, 0.95, k);
	}
	ALBEDO = c * mix(0.42, 1.0, ao);
	ROUGHNESS = r; SPECULAR = s;
	// 邊緣柔光，讓深色馬從背景中分離
	EMISSION = c * 0.22 * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
}
