shader_type spatial;
render_mode specular_disabled, cull_disabled, shadows_disabled;
#include "crowd_parts.gdshaderinc"
// 近處觀眾、牽馬人員與合照的人：二次元路人。臉只用簡單的眼、眉、嘴，不搶騎師的鋒頭
varying flat ivec3 id; varying flat vec4 rnd; varying flat vec3 cloth; varying flat vec4 mood; varying float ao;
float hs(float x) { return fract(sin(x * 91.7 + 4.1) * 4375.85); }
float ln(float x, float w) { float f = fwidth(x) * 0.8 + 0.0001; return smoothstep(w + f, w - f, abs(x)); }
float bd(float x, float a, float b) { float f = fwidth(x) * 0.8 + 0.0001; return smoothstep(a - f, a + f, x) * smoothstep(b + f, b - f, x); }
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz; vec4 c = INSTANCE_CUSTOM; Pose p = people_pose(o, c); int look = look_of(c); id = ivec3(int(UV2.x + 0.5) / 8 % 16, look / 2, look % 2);
	rnd = vec4(c.rg, hs(c.r + c.g * 3.0), hs(c.g * 7.0 + c.r)); cloth = COLOR.rgb; ao = COLOR.a; mood = vec4(p.arm, p.phone, p.shock, guided);
	people(VERTEX, NORMAL, UV2, o, c, p);
}
// 單位為頭高：q.x 左右、q.y 0 下巴到 1 頭頂
vec3 face(vec2 q, vec3 skin, vec3 hair) {
	int t = id.y; float ax = abs(q.x); float f = fwidth(q.y) * 0.8 + 0.0005; vec3 c = skin; vec3 shade = skin * vec3(0.86, 0.60, 0.56); vec3 ink = mix(vec3(0.030, 0.016, 0.018), hair, 0.35);
	bool kid = t == 8 || t == 9; bool old = t == 6 || t == 7; bool mid = t == 4 || t == 5 || t == 11; bool lady = t == 1 || t == 3 || t == 5 || t == 9; float joy = guided > 1.5 ? step(0.40, rnd.w) : mood.x;
	c = mix(c, skin * vec3(1.0, 0.68, 0.62), (kid ? 0.55 : (lady ? 0.40 : (old ? 0.30 : 0.12))) * smoothstep(1.0, 0.2, length((vec2(ax, q.y) - vec2(0.195, 0.300)) / vec2(0.065, 0.040))));
	vec2 e = vec2(ax - (0.140 + 0.010 * rnd.z), q.y - 0.425); float slim = rnd.w; vec2 r = kid ? vec2(0.052, 0.082) : (lady ? vec2(0.049, 0.066) : vec2(0.044, mix(0.036, 0.056, slim)));
	if (mid) r.y *= 0.80; bool shut = old && slim < 0.60 || joy > 0.5 && rnd.z > 0.45;
	if (shut) { float y = e.y - (joy > 0.5 ? 0.018 : 0.010) + 7.5 * e.x * e.x; c = mix(c, ink, smoothstep(0.009 + f, 0.009 - f, abs(y)) * step(abs(e.x), 0.055)); }      // 瞇瞇眼
	else {
		if (old) r.y *= 0.65; r.y *= 1.0 + 0.25 * mood.z; float d = length(e / r); float w = f / r.y; float white = smoothstep(1.0 + w, 1.0 - w, length((e - vec2(0.004, 0.0)) / (r * vec2(1.42, 0.98))));
		c = mix(c, vec3(0.93, 0.92, 0.93), white * (kid || lady ? 0.95 : 0.85)); vec3 iris = mix(vec3(0.050, 0.026, 0.018), vec3(0.16, 0.085, 0.045), smoothstep(0.3, -0.9, e.y / r.y)); c = mix(c, iris, smoothstep(1.0 + w, 1.0 - w, d) * white);
		c = mix(c, vec3(1.0), 0.95 * smoothstep(0.014 + f, 0.014 - f, length(vec2(q.x, e.y) - vec2(sign(q.x) * 0.143 - 0.014, 0.020)) ) * step(0.036, r.y));
		float lid = e.y - r.y * sqrt(max(1.0 - pow(abs(e.x - 0.004) / (r.x * 1.45), 2.4), 0.0)); c = mix(c, ink, smoothstep((lady ? 0.013 : 0.009) + f, (lady ? 0.013 : 0.009) - f, abs(lid)) * step(abs(e.x - 0.004), r.x * 1.45));
	}
	float by = e.y - 0.105 - (kid ? 0.012 : 0.0) + 0.35 * abs(e.x + 0.010) * (old ? 1.3 : 0.7) - 0.025 * mood.z; float bh = (lady ? 0.0065 : 0.012 + 0.008 * slim); vec3 bc = old ? hair * 0.85 : ink; c = mix(c, bc, smoothstep(bh + f, bh - f, abs(by)) * step(abs(e.x), 0.060));
	c = mix(c, shade, 0.85 * smoothstep(0.018, 0.010, length((q - vec2(0.004, 0.292)) * vec2(0.7, 1.6))));      // 鼻底
	// 嘴：平常一條線，歡呼張口笑，錯愕小圓口
	float lw = mix(0.052, 0.085, joy); float mx = ax / lw; float my = q.y - 0.170 - (0.012 + 0.020 * joy) * mx * mx + 0.006; float open = joy * 0.060 * sqrt(max(1.0 - mx * mx, 0.0));
	if (mood.z > 0.5) { c = mix(c, vec3(0.26, 0.05, 0.06), smoothstep(1.05, 0.90, length((q - vec2(0.0, 0.155)) / vec2(0.036, 0.050)))); }
	else { c = mix(c, vec3(0.42, 0.08, 0.09), step(mx, 1.0) * smoothstep(-open - f, -open + f, my) * step(my, 0.0) * step(0.004, open)); c = mix(c, vec3(0.95), step(0.02, open) * bd(my, -0.016, 0.0) * step(mx, 0.8)); c = mix(c, vec3(0.28, 0.08, 0.08), 0.9 * smoothstep(0.0055 + f, 0.0055 - f, abs(my)) * step(mx, 1.0)); }
	if (old || mid && rnd.w > 0.5) { float x = ax - 0.125 - 0.05 * (0.27 - q.y) * 4.0; c = mix(c, shade, 0.75 * smoothstep(0.006 + f, 0.006 - f, abs(x)) * bd(q.y, 0.170, 0.265)); }      // 法令紋
	if (old) c = mix(c, shade, 0.6 * smoothstep(0.005 + f, 0.005 - f, abs(fract((q.y - 0.60) * 16.0) - 0.5) / 16.0) * bd(q.y, 0.600, 0.72) * step(ax, 0.15));
	bool men = t == 4 || t == 6 || t == 11 || t == 10; if (men && rnd.z < 0.42) c = mix(c, old ? hair : ink * 1.4, bd(q.y, 0.198, 0.232 - 0.6 * ax * ax * 4.0) * step(ax, 0.095));      // 鬍子
	if ((t == 11 || t == 10) && rnd.z < 0.30) c = mix(c, mix(skin, ink, 0.6), smoothstep(0.03, 0.0, q.y - 0.10 - 1.6 * ax * ax * 2.2) * step(q.y, 0.42));
	if (rnd.w > (old ? 0.45 : (t == 2 || mid ? 0.62 : 0.84)) && !kid) { vec2 g = vec2(ax - 0.150, e.y + 0.004) / vec2(0.090, 0.070); float d = pow(pow(abs(g.x), 3.0) + pow(abs(g.y), 3.0), 0.333); float rim = smoothstep(0.10 + f * 14.0, 0.02, abs(d - 1.0)); rim = max(rim, step(ax, 0.062) * smoothstep(0.008 + f, 0.004, abs(e.y - 0.012))); rim = max(rim, step(0.235, ax) * smoothstep(0.008 + f, 0.004, abs(e.y - 0.012))); c = mix(c, rnd.z > 0.5 ? vec3(0.04, 0.03, 0.03) : vec3(0.22, 0.13, 0.07), rim); }      // 眼鏡
	return c;
}
void fragment() {
	int part = id.x; int t = id.y; int look = t * 2 + id.z; vec2 u = UV; vec3 skin = skin_of(rnd.y); vec3 hair = hair_of(look, rnd.x); vec3 acc = accent_of(rnd.x); vec3 top = cloth; vec4 W = WEAR[t]; vec3 c = top; float kind = rnd.z;
	vec3 pat = top;      // 上衣花樣：素色、橫紋、格紋、胸前圖樣
	bool plain = t == 2 || t == 6 || t == 7 || guided > 0.5;
	if (part <= 1 || part == 13 && t == 9) { float y = part == 1 ? u.y * 1.6 : u.y; if (!plain) { if (kind < 0.16) pat = mix(top, vec3(0.80), step(0.5, fract(y * 6.0))); else if (kind < 0.28) pat = mix(top, top * 0.45, max(step(0.72, fract(y * 5.0)), step(0.72, fract(u.x * 5.0))) * 0.8); } c = pat; }
	if (part == 0) {
		float ax = abs(u.x); if (!FRONT_FACING) c *= 0.6;
		if (t == 2) { float v = 0.02 + 0.13 * clamp((u.y - 0.42) / 0.6, 0.0, 1.0); c = mix(c, vec3(0.88), smoothstep(v + 0.01, v - 0.01, ax) * step(0.42, u.y)); c = mix(c, acc, step(ax, 0.030 + 0.012 * step(0.88, u.y)) * step(0.44, u.y) * step(ax, v)); c = mix(c, top * 0.4, max(ln(ax - v - 0.045 * smoothstep(0.42, 0.62, u.y), 0.006) * step(0.45, u.y), ln(u.x, 0.004) * step(u.y, 0.42))); }
		else if (t == 6) { float v = 0.02 + 0.16 * clamp((u.y - 0.55) / 0.5, 0.0, 1.0); c = mix(c, vec3(0.80, 0.78, 0.72), smoothstep(v + 0.01, v - 0.01, ax) * step(0.55, u.y)); c = mix(c, top * 0.45, ln(u.x, 0.005) * step(u.y, 0.55)); }
		else if (t == 4 || t == 11 && kind > 0.7) { c = mix(c, vec3(0.75), step(0.97, u.y)); c = mix(c, top * 0.5, ln(u.x, 0.005) * step(0.74, u.y)); }
		else if ((t == 0 || t == 10 || t == 3 || t == 5) && kind > 0.45) { float v = 0.055 + 0.03 * u.y; c = mix(c, kind > 0.72 ? vec3(0.78, 0.77, 0.74) : accent_of(rnd.y), smoothstep(v + 0.01, v - 0.01, ax)); c = mix(c, top * 0.45, ln(ax - v, 0.006)); }      // 外套敞開
		else if (!plain && kind > 0.30 && kind < 0.44) c = mix(c, acc, step(length(vec2(u.x * 1.4, (u.y - 0.66) * 0.8)), 0.11));
		if (guided > 0.5 && guided < 1.5) { float v = bd(u.y, 0.20, 0.86); c = mix(c, vec3(0.70, 0.71, 0.70), v * step(ax, 0.30)); c = mix(c, mix(top, vec3(0.75, 0.42, 0.05), 0.75), v * step(ax, 0.30) * max(step(u.y, 0.25), step(0.81, u.y))); }      // 工作背心
		c = mix(c, c * 0.62, ln(u.y - 0.02, 0.012));
	}
	else if (part == 1) { c = t == 6 ? vec3(0.80, 0.78, 0.72) : c * 0.94; float s = W.x; if (guided > 0.5) s = max(s, 0.40); c = mix(c, c * 0.55, ln(u.y - s + 0.03, 0.006)); c = mix(c, t == 2 ? vec3(0.88) : skin, smoothstep(-0.004, 0.004, u.y - s)); }
	else if (part == 2) { vec3 b = guided > 0.5 && guided < 1.5 ? vec3(0.045, 0.050, 0.070) : bottom_of(look, top, rnd.y); float s = guided > 0.5 && guided < 1.5 ? 1.0 : W.y; c = mix(b, b * 0.55, ln(u.y - s + 0.025, 0.006)); c = mix(c, u.y > 0.86 ? vec3(0.80) : skin, smoothstep(-0.004, 0.004, u.y - s)); }
	else if (part == 13) { if (t != 9) { c = bottom_of(look, top, rnd.y); if (kind > 0.6) c = mix(c, c * 0.55, step(0.80, fract(u.x * 12.0))); } c = mix(c, c * 0.55, ln(u.y - 0.93, 0.015)); if (!FRONT_FACING) c *= 0.5; }
	else if (part == 3) { c = kind < 0.35 ? vec3(0.62) : (kind < 0.7 ? vec3(0.035, 0.030, 0.032) : vec3(0.17, 0.08, 0.04)); if (t == 2) c = vec3(0.03); }
	else if (part == 4) c = skin;
	else if (part == 5) { bool bald = look == 12; float up = look == 9 ? 0.86 : 0.80; if (!bald && (u.y > up || abs(u.x) > 0.5 && u.y > 0.35)) c = hair; else { c = skin; if (abs(u.x) < 0.32 && u.y < 0.80) c = face(u, skin, hair); } }
	else if (part == 6) { float q = u.x * 11.0; float n = hs(floor(q)); float z = 1.0 - abs(fract(q) * 2.0 - 1.0); c = mix(hair, hair * 0.55, smoothstep(0.75, 1.0, u.y)); c = mix(c, hair * 1.6 + 0.045, bd(u.y, 0.36 - 0.10 * n * z, 0.44 + 0.12 * hs(n * 7.0) * z) * 0.75); if (!FRONT_FACING) c = hair * 0.45; }
	else if (part == 7) { c = guided > 0.5 && guided < 1.5 ? top * 0.8 : accent_of(rnd.y + 0.2); if (t == 5) c = vec3(0.66, 0.50, 0.28); c = mix(c, c * 0.4, bd(u.y, 0.86, 1.05) * float(t != 4)); if (!FRONT_FACING) c *= 0.5; }
	else if (part == 8) { c = acc; c = mix(c, c * 0.5, max(ln(u.y - 0.5, 0.015), ln(u.y - 0.92, 0.02))); }
	else if (part == 9) { c = vec3(0.02); if (night > 0.0) EMISSION = vec3(0.10, 0.13, 0.18) * night; }
	else if (part == 10) { c = brolly_of(rnd.x) * (fract(u.x) < 0.5 ? 1.0 : 0.90); if (!FRONT_FACING) c *= 0.7; }
	else if (part == 11) c = vec3(0.25);
	else if (part == 12) c = kind > 0.5 ? vec3(0.86) : acc + 0.1;
	ALBEDO = c * mix(0.72, 1.0, ao); ROUGHNESS = 1.0; AO = 0.55; AO_LIGHT_AFFECT = 0.0;      // 壓低環境光，膚色才不會過曝
	if (part == 5) NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, 0.35));      // 臉部陰影減弱
}
void light() {      // 兩段式明暗，亮度跟著場景，夜間與陰雨才會一致
	float h = dot(NORMAL, LIGHT) * 0.5 + 0.5; float k = smoothstep(0.47, 0.53, h) * ATTENUATION; DIFFUSE_LIGHT += LIGHT_COLOR / PI * mix(vec3(0.15, 0.13, 0.18), vec3(0.43), k);
}
