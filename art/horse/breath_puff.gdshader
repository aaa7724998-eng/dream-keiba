shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
// 噴氣的白霧。原點為 Head 骨；VERTEX = 亂數，UV2.x = 左右鼻孔，t = 噴出後秒數
uniform float t = 0.0;
varying float a;
void vertex() {
	vec3 r = VERTEX; float age = clamp((t - UV2.y * 0.22) / 0.62, 0.0, 1.0); float s = UV2.x * 2.0 - 1.0; float go = 1.0 - pow(1.0 - age, 2.2);
	vec3 p = vec3(s * 0.045, -0.44, 0.36) + (vec3(s * 0.20 + (r.x - 0.5) * 0.25, -0.42 + (r.y - 0.5) * 0.25, 0.55 + r.z * 0.35)) * go;
	float w = mix(0.025, 0.17, go); vec3 v = (MODELVIEW_MATRIX * vec4(p, 1.0)).xyz + vec3((UV - 0.5) * 2.0 * w, 0.0);
	POSITION = PROJECTION_MATRIX * vec4(v, 1.0); a = step(0.001, age) * (1.0 - age) * 0.34;
}
void fragment() { vec2 q = UV - 0.5; ALBEDO = vec3(0.86, 0.89, 0.92); ALPHA = a * smoothstep(0.25, 0.02, dot(q, q)); }
