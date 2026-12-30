// 近處的人：姿勢（模型與描邊共用）。COLOR：rgb 衣服色、a 深縫；UV2.x = 動作種類（1 手臂 2 腿 3 裙 4 手提物）+ 部位 × 8 + 款式 × 128（0 都有），UV2.y 0 根部到 1 末端
#include "crowd.gdshaderinc"
uniform float guided = 0.0;      // 0 觀眾 1 牽馬人員 2 合照
uniform float step_len = 0.45;
mat3 rx(float a) { float s = sin(a); float c = cos(a); return mat3(vec3(1, 0, 0), vec3(0, c, s), vec3(0, -s, c)); }
mat3 rz(float a) { float s = sin(a); float c = cos(a); return mat3(vec3(c, s, 0), vec3(-s, c, 0), vec3(0, 0, 1)); }
Pose people_pose(vec3 o, vec4 c) { Pose p = crowd_pose(o, c); if (guided > 0.5) { p.up = 1.0; p.arm = 0.0; p.phone = 0.0; p.shock = 0.0; p.hop = 0.0; } return p; }
void people(inout vec3 v, inout vec3 n, vec2 k, vec3 o, vec4 c, Pose p) {
	int look = look_of(c); int t = look / 2; int pk = int(k.x + 0.5); int part = (pk / 8) % 16; int var = pk / 128; k.x = float(pk % 8); float s = v.x < 0.0 ? -1.0 : 1.0; vec4 A = ARM[t]; vec4 L = LEG[t]; float size = WEAR[t].z / 1.70;
	bool brolly = guided < 0.5 && has_brolly(c); bool hide = var > 0 && var != look % 2 + 1 || part == 9 && p.phone < 0.5 || (part == 10 || part == 11) && !brolly || part == 7 && brolly;
	if (k.x > 0.5 && k.x < 1.5) {
		float idle = fract(c.g * 7.7 + c.r * 3.1); vec4 q = vec4(0.06, 0.07, -0.22, 0.0);      // 肩前後、肩外張、肘、往內
		if (guided < 0.5) {
			if (idle > 0.70) q = vec4(-0.10, 0.05, -1.25, 0.16); else if (idle > 0.45) q = vec4(0.16, 0.16, -0.55, 0.0);      // 雙手握在身前、插口袋
			q = mix(q, vec4(-2.80 + 0.22 * p.sway, -0.24, -0.30 - 0.25 * max(p.sway, 0.0), 0.0), p.arm); q = mix(q, vec4(-0.90, 0.02, -1.45, 0.115), p.phone); q = mix(q, vec4(-0.72, 0.02, -2.38, 0.10), p.shock);
			if (brolly && s > 0.0) q = vec4(-0.30, 0.02, -1.35, 0.06);
		} else if (guided < 1.5) q = s < 0.0 ? vec4(-1.42, 0.42, -0.16, 0.0) : vec4(0.40 * sin(clock) * walk, 0.10, -0.35 - 0.20 * sin(clock) * walk, 0.0);
		else q = mix(vec4(0.05, 0.08, -0.25, 0.0), vec4(-2.70 - 0.10 * sin(clock * 3.0 + c.r * 30.0), -0.18, -0.35 + 0.25 * sin(clock * 3.0 + c.r * 30.0), 0.0), s > 0.0 ? flag_of(c) : c.a);
		float w = smoothstep(0.42, 0.58, k.y); vec3 e = vec3(A.x * s, A.w, A.z); mat3 m = rx(q.z * w); v = m * (v - e) + e; n = m * n; e = vec3(A.x * s, A.y, A.z); m = rz(q.y * s) * rx(q.x); v = m * (v - e) + e; n = m * n; v.x -= s * q.w * k.y * size;
	} else if (k.x > 1.5 && k.x < 2.5) {
		if (walk > 0.0) { float a = clock + (s > 0.0 ? 0.0 : PI); float bend = 0.95 * pow(max(sin(a + 1.9), 0.0), 1.5) + 0.08; float hip = -step_len * sin(a + PI) - 0.10 * bend; float w = smoothstep(0.42, 0.58, k.y); vec3 j = vec3(v.x, L.z, 0.0); mat3 m = rx(bend * walk * w); v = m * (v - j) + j; n = m * n; j.y = L.y; m = rx(hip * walk); v = m * (v - j) + j; n = m * n; }
		else { float open = (fract(c.r * 5.3) - 0.35) * 0.05 * size; v.x += s * open * k.y; v.z += s * (fract(c.g * 3.3) - 0.5) * 0.12 * size * k.y; }
	} else if (k.x > 2.5 && k.x < 3.5) { v.z += 0.05 * sin(clock) * walk * k.y; v.x += 0.012 * p.sway * bounce * k.y; }
	else if (guided < 0.5) { float lean = 0.02 * sin(clock * (0.5 + c.r * 0.5) + c.g * 40.0); v.x += lean * smoothstep(L.y, A.y, v.y) * size; }
	if (k.x > 3.5 && p.arm > 0.4) hide = true;
	if (walk > 0.0) v.y += 0.016 * cos(clock * 2.0) * walk;
	v.y += p.hop; if (guided < 0.5) v.y -= flag_of(c) * (1.0 - p.up) * SEAT[t];      // 坐著的立體模型往下沉，腿要用桌子擋住
	if (hide) v = vec3(0.0);
	if (guided < 0.5) { vec2 f = normalize(focus.xz - o.xz + vec2(0.001)); mat3 r = mat3(vec3(f.y, 0.0, -f.x), vec3(0, 1, 0), vec3(f.x, 0.0, f.y)); v = r * v; n = r * n; }
}
