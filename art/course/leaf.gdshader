shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// 強風吹起的葉片與草屑（沙地賽場為沙粒），往下風處橫飛
uniform vec3 center; uniform vec3 drift; uniform float clock = 0.0; uniform float amount = 0.0; uniform float sand = 0.0; uniform vec3 light = vec3(1.0);
varying vec3 c;
void vertex() {
	vec3 box = vec3(30.0, 5.2, 30.0); float k = UV2.y; vec3 v = VERTEX; float sp = 0.8 + 0.6 * k;
	vec3 p = center + (fract(v + (drift * sp - center) / box) - 0.5) * box; p.y += sin(clock * (1.6 + k) + k * 40.0) * 0.35;
	float d = distance(p, CAMERA_POSITION_WORLD); float t = clock * (5.0 + 7.0 * k) + k * 50.0; vec3 x = vec3(cos(t), 0.4 * sin(t * 1.3), sin(t)); vec3 y = normalize(cross(x, vec3(sin(t * 0.7), 1.0, cos(t * 0.6))));
	float on = step(UV2.x, amount) * step(1.5, d) * step(abs(p.x - center.x), 14.0) * step(abs(p.z - center.z), 14.0); float s = mix(0.016 + 0.020 * k, 0.012, sand) * on; vec2 u = UV * 2.0 - 1.0; p += x * u.x * s * 1.5 + y * u.y * s;
	c = mix(k < 0.5 ? vec3(0.16, 0.24, 0.05) : (k < 0.8 ? vec3(0.32, 0.24, 0.07) : vec3(0.28, 0.12, 0.04)), vec3(0.42, 0.32, 0.21), sand) * light * (0.75 + 0.35 * abs(sin(t)));
	VERTEX = p; POSITION = on > 0.0 ? PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0) : vec4(2.0, 2.0, 2.0, 1.0);
}
void fragment() { ALBEDO = c; }
