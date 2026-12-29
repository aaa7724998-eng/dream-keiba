shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 雨點落地的小水花
uniform vec3 center; uniform vec4 ground;     // y = ground.x + ground.y * x + ground.z * z
uniform float clock = 0.0; uniform float amount = 0.0; uniform vec3 tint : source_color = vec3(0.8, 0.85, 0.9);
varying float life;
vec2 hash2(vec2 p) { vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973)); q += dot(q, q.yzx + 33.33); return fract((q.xx + q.yz) * q.zy); }
void vertex() {
	float t = clock * 3.2 + VERTEX.z; life = fract(t); vec2 h = hash2(VERTEX.xy * 517.0 + mod(floor(t), 97.0) * 7.1);
	const float B = 34.0;
	vec2 xz = center.xz + (fract(h - center.xz / B) - 0.5) * B;
	vec3 p = vec3(xz.x, ground.x + ground.y * xz.x + ground.z * xz.y, xz.y);
	vec3 r = INV_VIEW_MATRIX[0].xyz; float s = 0.018 + 0.030 * sqrt(life);
	p += r * (UV.x * 2.0 - 1.0) * s + vec3(0.0, 1.0, 0.0) * UV.y * s * 1.5;
	POSITION = UV2.x < amount ? PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0) : vec4(2.0, 2.0, 2.0, 1.0);
}
void fragment() {
	// 皇冠狀：中央空、兩側往外上揚
	vec2 q = vec2(abs(UV.x * 2.0 - 1.0), UV.y); float edge = 0.25 + 0.6 * q.y;
	ALBEDO = tint; ALPHA = (1.0 - smoothstep(0.10, 0.28, abs(q.x - edge))) * smoothstep(1.0, 0.5, q.y + life * 0.5) * (1.0 - life) * 0.55;
}
