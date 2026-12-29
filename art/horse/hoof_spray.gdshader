shader_type spatial;
render_mode cull_disabled, specular_disabled, shadows_disabled;
// 蹄子離地時帶起的草屑與泥水。整匹馬一次繪製，位置全由步伐相位算出，重播與慢動作結果一致。
// VERTEX = 三個亂數，UV = 角落，UV2 = (第幾隻腳 0 右後 1 左後 2 右前 3 左前, 亂數)
uniform float stride_count = 0.0;   // 累計步數，小數部分即 stride_phase
uniform float speed = 16.0; uniform float stride = 7.0;
uniform float right_lead = 0.0;
uniform float amount = 0.0; uniform float wet = 0.0;
uniform vec3 soil : source_color = vec3(0.24, 0.17, 0.09); uniform vec3 water : source_color = vec3(0.60, 0.62, 0.62);
uniform float snow = 0.0;            // 雪地：揚起雪粉
varying float fade; varying float is_water;
void vertex() {
	int k = int(UV2.x + 0.5); vec3 r = VERTEX;
	int m = right_lead > 0.5 ? (k ^ 1) : k;                       // 右領先腳左右對調
	float land = m == 0 ? 0.0 : (m == 1 ? 0.15 : (m == 2 ? 0.35 : 0.52));
	float x = stride_count - land - 0.15 - r.z * 0.05; float a = fract(x); float n = floor(x);
	vec3 q = fract(r + fract(vec3(n * 0.618, n * 0.414, n * 0.732)));   // 每一步都不同
	float sec = a * stride / max(speed, 1.0);
	is_water = step(q.z, wet * 0.45 * (1.0 - snow));
	float up = mix(1.2, 3.6, q.x) * (1.0 - 0.25 * is_water); float side = (q.y - 0.5) * 2.4;
	float z0 = k < 2 ? -1.05 : 0.10;
	vec3 p = vec3((k & 1) == 1 ? 0.13 : -0.13, 0.03, z0) + vec3(side, up, mix(0.5, 4.0, q.z) - speed) * sec; p.y -= 4.9 * sec * sec;
	float alive = step(UV2.y, amount) * step(0.0, p.y) * step(sec, 0.75);
	float size = mix(0.008, 0.028, q.x * q.y) * (1.0 + snow * (0.5 + 2.0 * sec)) * (1.0 + is_water * sec);
	vec3 c = (MODELVIEW_MATRIX * vec4(p, 1.0)).xyz; vec2 u = UV * 2.0 - 1.0; float t = q.x * 6.28 + sec * 14.0 * (1.0 - is_water);
	u = mat2(vec2(cos(t), sin(t)), vec2(-sin(t), cos(t))) * u; if (is_water > 0.5) u.y *= 1.6;
	c.xy += u * size; fade = alive; VERTEX = c; NORMAL = vec3(0.0, 0.0, 1.0);
	POSITION = alive > 0.5 ? PROJECTION_MATRIX * vec4(c, 1.0) : vec4(2.0, 2.0, 2.0, 1.0);
}
void fragment() {
	vec2 u = UV * 2.0 - 1.0; if (dot(u, u) > 1.0) discard;
	ALBEDO = mix(soil * (1.0 - 0.45 * wet), water, is_water * 0.35); ALBEDO = mix(ALBEDO, vec3(0.62, 0.66, 0.72), snow * 0.85); NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz + VIEW * 0.4);
}
