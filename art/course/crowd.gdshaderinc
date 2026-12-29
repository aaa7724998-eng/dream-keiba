// 觀眾共用：情緒、靠近馬群時的反應。每個人的差異來自 INSTANCE_CUSTOM（rg 亂數，b = 坐著，a = 屋簷下）
uniform float clock = 0.0; uniform vec3 focus = vec3(0.0);
uniform float stand = 0.0; uniform float raise = 0.0; uniform float phone = 0.0; uniform float shock = 0.0; uniform float bounce = 0.0; uniform float react = 0.0; uniform float tempo = 5.0;
uniform float rain = 0.0; uniform float night = 0.0; uniform float walk = 0.0;
struct Pose { float up; float arm; float phone; float shock; float hop; float sway; };
float over(float r, float v) { return smoothstep(r, r + 0.08, v); }
Pose crowd_pose(vec3 o, vec4 c) {
	float d = distance(o.xz, focus.xz) / 45.0; float e = react * exp(-d * d); Pose p;
	p.up = over(c.r, stand + e * 0.5); p.arm = over(fract(c.r * 7.31 + c.g), raise + e * 0.35);
	p.phone = over(fract(c.g * 5.17 + 0.3), phone + e * 0.12) * (1.0 - p.arm); p.shock = over(fract(c.r * 3.7 + c.g * 11.3), shock) * (1.0 - p.phone);
	p.sway = sin(clock * tempo * (0.8 + 0.4 * c.g) + c.r * 40.0);
	p.hop = abs(p.sway) * bounce * 0.11 * max(p.up, 1.0 - c.b) * step(c.g, 0.55); return p;
}
vec3 skin_of(float r) { return mix(vec3(0.60, 0.40, 0.29), vec3(0.74, 0.53, 0.40), r); }
vec3 hair_of(float r) { r = fract(r * 17.0); return r < 0.70 ? vec3(0.022, 0.018, 0.016) : (r < 0.82 ? vec3(0.09, 0.045, 0.02) : (r < 0.90 ? vec3(0.62, 0.62, 0.60) : (r < 0.95 ? vec3(0.03, 0.10, 0.30) : vec3(0.70, 0.66, 0.55)))); }
vec3 brolly_of(float r) { r = fract(r * 29.0); return r < 0.45 ? vec3(0.70, 0.73, 0.75) : (r < 0.62 ? vec3(0.03, 0.03, 0.04) : (r < 0.75 ? vec3(0.03, 0.10, 0.30) : (r < 0.88 ? vec3(0.50, 0.05, 0.06) : vec3(0.05, 0.28, 0.20)))); }
