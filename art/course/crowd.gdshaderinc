// 觀眾共用：長相、情緒、靠近馬群時的反應。INSTANCE_CUSTOM：rg 亂數，b = 坐著 + 2 × 長相（0 到 23），a = 屋簷下
#include "crowd_types.gdshaderinc"
uniform float clock = 0.0; uniform vec3 focus = vec3(0.0);
uniform float stand = 0.0; uniform float raise = 0.0; uniform float phone = 0.0; uniform float shock = 0.0; uniform float bounce = 0.0; uniform float react = 0.0; uniform float tempo = 5.0;
uniform float rain = 0.0; uniform float night = 0.0; uniform float walk = 0.0;
struct Pose { float up; float arm; float phone; float shock; float hop; float sway; };
float over(float r, float v) { return smoothstep(r, r + 0.08, v); }
int look_of(vec4 c) { return int(floor(c.b * 0.5 + 0.02)); }      // 長相 = 種類 × 2 + 款式
float flag_of(vec4 c) { return c.b - 2.0 * float(look_of(c)); }
Pose crowd_pose(vec3 o, vec4 c) {
	float sit = flag_of(c); float d = distance(o.xz, focus.xz) / 45.0; float e = react * exp(-d * d); Pose p; int t = look_of(c) / 2; bool old = t == 6 || t == 7; bool kid = t == 8 || t == 9;
	p.up = over(c.r, stand + e * 0.5); p.arm = over(fract(c.r * 7.31 + c.g), (raise + e * 0.35) * (old ? 0.45 : (kid ? 1.25 : 1.0)));
	p.phone = kid ? 0.0 : over(fract(c.g * 5.17 + 0.3), (phone + e * 0.12) * (old ? 0.4 : 1.0)) * (1.0 - p.arm); p.shock = over(fract(c.r * 3.7 + c.g * 11.3), shock) * (1.0 - p.phone);
	p.sway = sin(clock * tempo * (0.8 + 0.4 * c.g) + c.r * 40.0);
	p.hop = abs(p.sway) * bounce * 0.11 * max(p.up, 1.0 - sit) * step(c.g, 0.55) * (old ? 0.15 : 1.0); return p;
}
bool has_brolly(vec4 c) { return fract(c.g * 13.0) + 0.001 < rain * 0.8 && c.a < 0.5; }
vec3 skin_of(float r) { r = fract(r * 23.0); return mix(vec3(0.76, 0.50, 0.37), vec3(0.92, 0.69, 0.55), r); }
vec3 hair_of(int look, float r) {
	r = fract(r * 17.0); int t = look / 2;
	if (t == 6 || t == 7) return mix(vec3(0.26, 0.26, 0.28), vec3(0.68, 0.67, 0.67), r);
	if ((t == 4 || t == 5) && r > 0.60) return mix(vec3(0.05, 0.045, 0.045), vec3(0.24, 0.23, 0.23), r * 2.0 - 1.0);
	if (r < 0.38) return vec3(0.042, 0.036, 0.046); if (r < 0.66) return vec3(0.075, 0.042, 0.028); if (r < 0.90 || t == 8 || t == 9 || t == 2) return vec3(0.13, 0.062, 0.028);
	return r < 0.94 ? vec3(0.42, 0.26, 0.10) : (r < 0.97 ? vec3(0.22, 0.05, 0.05) : vec3(0.07, 0.10, 0.22));
}
vec3 brolly_of(float r) { r = fract(r * 29.0); return r < 0.45 ? vec3(0.70, 0.73, 0.75) : (r < 0.62 ? vec3(0.03, 0.03, 0.04) : (r < 0.75 ? vec3(0.03, 0.10, 0.30) : (r < 0.88 ? vec3(0.50, 0.05, 0.06) : vec3(0.05, 0.28, 0.20)))); }
// 下身：西裝褲跟著上衣，其他人以牛仔藍、卡其、黑、灰為主
vec3 bottom_of(int look, vec3 cloth, float r) {
	r = fract(r * 9.0); int t = look / 2; if (t == 2) return cloth * 0.92;
	if (t == 1 || t == 7) return r < 0.30 ? vec3(0.05, 0.06, 0.12) : (r < 0.55 ? vec3(0.42, 0.35, 0.26) : (r < 0.75 ? vec3(0.30, 0.10, 0.10) : (r < 0.9 ? vec3(0.10, 0.17, 0.13) : vec3(0.55, 0.52, 0.50))));
	return r < 0.38 ? vec3(0.055, 0.095, 0.20) : (r < 0.55 ? vec3(0.035, 0.036, 0.045) : (r < 0.75 ? vec3(0.36, 0.28, 0.18) : (r < 0.90 ? vec3(0.16, 0.16, 0.17) : vec3(0.14, 0.15, 0.08))));
}
// 帽子、包包、披肩、領帶
vec3 accent_of(float r) { r = fract(r * 31.0 + 0.37); return r < 0.25 ? vec3(0.42, 0.24, 0.10) : (r < 0.42 ? vec3(0.03, 0.03, 0.04) : (r < 0.58 ? vec3(0.04, 0.09, 0.24) : (r < 0.72 ? vec3(0.44, 0.05, 0.06) : (r < 0.88 ? vec3(0.62, 0.56, 0.45) : vec3(0.08, 0.24, 0.14))))); }
