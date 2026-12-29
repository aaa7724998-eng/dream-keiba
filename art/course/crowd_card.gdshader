shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled, shadows_disabled;
#include "crowd.gdshaderinc"
// 看台與遠處觀眾：每人一張面向鏡頭的小卡（2 個三角面），人形由片段著色器畫出
varying flat vec4 pose; varying flat vec4 id; varying flat vec3 cloth; varying flat vec2 face; varying flat float sway; varying vec2 q;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz; vec4 c = INSTANCE_CUSTOM; Pose p = crowd_pose(o, c); vec2 d = normalize(CAMERA_POSITION_WORLD.xz - o.xz); vec3 right = vec3(d.y, 0.0, -d.x);
	vec2 f = normalize(focus.xz - o.xz + vec2(0.001)); face = vec2(dot(f, vec2(right.x, right.z)), dot(f, d));
	q = vec2((UV.x - 0.5) * 1.16, (1.0 - UV.y) * 2.14);
	float sit = c.b * (1.0 - p.up) * 0.46; pose = vec4(p.arm, p.phone, p.shock, sit - p.hop); id = c; cloth = COLOR.rgb; sway = p.sway;
	VERTEX = right * q.x + vec3(0.0, q.y, 0.0); NORMAL = normalize(vec3(d.x, 0.9, d.y));
}
float seg(vec2 p, vec2 a, vec2 b) { vec2 e = b - a; vec2 w = p - a; return length(w - e * clamp(dot(w, e) / dot(e, e), 0.0, 1.0)); }
void fragment() {
	vec2 p = q; p.y += pose.w; float m = abs(p.x); float s = sign(p.x);
	if (q.y < 0.0) discard;
	vec3 c = vec3(-1.0);
	// 傘
	float br = step(fract(id.g * 13.0) + 0.001, rain * 0.8) * (1.0 - id.a);
	vec2 u = p - vec2(0.0, 1.72);
	if (br > 0.5 && u.y > 0.0 && dot(u / vec2(0.55, 0.30), u / vec2(0.55, 0.30)) < 1.0) c = brolly_of(id.r) * (0.75 + 0.8 * u.y + 0.15 * step(0.5, fract((p.x + 0.55) * 2.7)));
	else {
		float lean = face.x * 0.05; vec2 h = p - vec2(lean, 1.50);
		vec3 skin = skin_of(id.g); float hd = length(h / vec2(0.105, 0.135));
		if (hd < 1.0) { bool f = face.y > -0.1 && h.y < 0.045 && (h.x - face.x * 0.09) * sign(face.x) > -0.10 + 0.05 * abs(face.x); c = f ? skin : hair_of(id.r); }
		// 手臂：垂下、高舉、舉手機、抱頭
		vec2 sh = vec2(0.19, 1.28); vec2 el = vec2(0.26, 1.02); vec2 ha = vec2(0.20, 0.84); float w = sway * 0.07;
		el = mix(el, vec2(0.29, 1.50), pose.x); ha = mix(ha, vec2(0.25 + w * s, 1.86 + w), pose.x);
		el = mix(el, vec2(0.25, 1.16), pose.y); ha = mix(ha, vec2(0.07, 1.42), pose.y); el = mix(el, vec2(0.32, 1.40), pose.z); ha = mix(ha, vec2(0.10, 1.56), pose.z);
		vec2 a = vec2(m, p.y); float arm = min(seg(a, sh, el), seg(a, el, ha));
		if (length(a - ha) < 0.055) c = skin;
		else if (arm < 0.048) c = cloth * 0.86;
		if (pose.y > 0.5 && m < 0.035 && abs(p.y - 1.46) < 0.075) c = vec3(0.02, 0.02, 0.025);
		if (c.r < 0.0 && p.y < 1.36 && p.y > 0.80 && m < 0.20 + 0.03 * smoothstep(1.36, 1.20, p.y) - 0.10 * smoothstep(1.28, 1.36, p.y)) c = cloth * (0.80 + 0.35 * (p.y - 0.8)) * (m < 0.02 && id.r > 0.5 ? 0.6 : 1.0);
		if (c.r < 0.0 && p.y <= 0.80 && m < 0.17 && m > 0.018) c = mix(vec3(0.03, 0.04, 0.07), vec3(0.22, 0.20, 0.17), step(0.7, fract(id.g * 9.0)));
	}
	if (c.r < 0.0) discard;
	if (night > 0.0 && pose.y > 0.5 && c.b < 0.03 && m < 0.035) EMISSION = vec3(0.55, 0.70, 0.95) * night;     // 手機螢幕
	ALBEDO = c * mix(1.0, 0.70, id.a) * (0.82 + 0.18 * smoothstep(0.0, 0.5, q.y));
}
