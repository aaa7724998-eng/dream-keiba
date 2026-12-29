shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled, cull_disabled, shadows_disabled;
#include "crowd.gdshaderinc"
// 近處觀眾與牽馬人員：真正的模型。UV2.x = 部位：0 身體 1 頭 3 手臂 4 腿 5 傘 6 手機
uniform float guided = 0.0;      // 1 = 牽馬人員：朝向由實例決定，不看馬群
varying vec3 col; varying vec3 head; varying flat vec2 tone;
mat3 rx(float a) { float s = sin(a); float c = cos(a); return mat3(vec3(1, 0, 0), vec3(0, c, s), vec3(0, -s, c)); }
mat3 rz(float a) { float s = sin(a); float c = cos(a); return mat3(vec3(c, s, 0), vec3(-s, c, 0), vec3(0, 0, 1)); }
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz; vec4 c = INSTANCE_CUSTOM; Pose p = crowd_pose(o, c); int k = int(UV2.x + 0.5); float s = sign(VERTEX.x); vec3 v = VERTEX; vec3 n = NORMAL; bool hide = false;
	if (guided > 0.5) { p.up = 1.0; p.arm = 0.0; p.phone = 0.0; p.shock = 0.0; p.hop = 0.0; }
	col = COLOR.rgb; head = vec3(k == 1 ? VERTEX.z : 9.0, VERTEX.y, VERTEX.x); tone = c.rg;
	if (k == 3) {
		vec3 j = vec3(0.20 * s, 1.36, 0.0); float a = -0.10; float o2 = 0.10;
		a = mix(a, -2.75 + 0.25 * p.sway, p.arm); o2 = mix(o2, 0.30, p.arm); a = mix(a, -1.55, p.phone); o2 = mix(o2, -0.35, p.phone); a = mix(a, -2.55, p.shock); o2 = mix(o2, -0.35, p.shock);
		if (guided > 0.5) { a = s > 0.0 ? -1.15 : -0.35 * sin(clock); o2 = s > 0.0 ? 0.35 : 0.08; }
		if (guided > 1.5) { a = -0.08 - (s > 0.0 ? c.b : c.a) * (2.75 + 0.12 * sin(clock * 3.0 + c.r * 30.0)); o2 = 0.09 + 0.12 * c.b; }      // 合照：b、a 為左右手舉起的程度
		mat3 m = rz(o2 * s) * rx(a); bool hand = v.y < 0.84; v = m * (v - j) + j; n = m * n; col = hand ? skin_of(c.g) : col * 0.88;
	} else if (k == 1) { }
	else if (k == 4) { col = mix(vec3(0.03, 0.04, 0.07), vec3(0.22, 0.20, 0.17), step(0.7, fract(c.g * 9.0))); if (walk > 0.0) { float a = 0.5 * s * sin(clock) * walk; vec3 j = vec3(v.x, 0.86, 0.0); v = rx(a) * (v - j) + j; } }
	else if (k == 5) { hide = fract(c.g * 13.0) + 0.001 > rain * 0.8 || (c.a > 0.5 && guided < 1.5) || guided > 0.5; col = brolly_of(c.r) * (0.9 + 0.1 * COLOR.r); }
	else if (k == 6) { hide = p.phone < 0.5; col = vec3(0.02); }
	v.y += p.hop; if (hide) v = vec3(0.0);
	if (guided < 0.5) { vec2 f = normalize(focus.xz - o.xz + vec2(0.001)); mat3 r = mat3(vec3(f.y, 0.0, -f.x), vec3(0, 1, 0), vec3(f.x, 0.0, f.y)); v = r * v; n = r * n; }
	VERTEX = v; NORMAL = n;
}
void fragment() {
	vec3 a = col; if (head.x < 5.0) a = (head.x > 0.035 + 0.10 * smoothstep(1.60, 1.67, head.y) && abs(head.z) < 0.088) ? skin_of(tone.y) : hair_of(tone.x);
	ALBEDO = a; ROUGHNESS = 1.0; }
