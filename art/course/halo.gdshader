shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// 夜間燈具的光暈，面向鏡頭；霧雨雪時變大
uniform float power = 1.0; uniform float haze = 0.0; uniform vec3 tint : source_color = vec3(1.0, 0.95, 0.84);
varying float f;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz; vec3 to = CAMERA_POSITION_WORLD - o; float d = length(to); to /= d;
	f = smoothstep(-0.30, 0.45, dot(to, normalize(MODEL_MATRIX[2].xyz))) * 0.85 + 0.15;      // 從燈後方看較暗
	float s = length(MODEL_MATRIX[0].xyz) * (1.0 + haze * 1.1); vec2 q = (UV * 2.0 - 1.0) * s;
	VERTEX = (vec4(INV_VIEW_MATRIX[0].xyz * q.x + INV_VIEW_MATRIX[1].xyz * q.y + to * 1.5 + o, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(VERTEX, 1.0);
}
void fragment() {
	vec2 u = UV * 2.0 - 1.0; float r = length(u); float core = exp(-r * r * 60.0) * 1.3; float glow = pow(max(1.0 - r, 0.0), 3.0) * (0.30 + 0.35 * haze);
	ALBEDO = tint; ALPHA = clamp((core + glow) * power * f, 0.0, 1.0);
}
