shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, shadows_disabled, specular_disabled, unshaded;
// 頒獎彩帶。位置全由 t 決定，可倒轉。VERTEX = 三個亂數，UV = 角落，UV2 = 亂數
uniform float t = 0.0; uniform vec3 box = vec3(9.0, 9.0, 5.0); uniform float light = 1.0;
varying flat vec3 col;
void vertex() {
	vec3 r = VERTEX; float fall = 1.1 + 0.7 * UV2.x; float born = r.y * 5.0; float a = max(t - born, 0.0); float k = a * fall; float turn = floor(k / box.y);
	vec3 p = vec3((r.x - 0.5) * box.x + sin(a * 1.7 + UV2.y * 40.0) * 0.35, box.y - mod(k, box.y), (r.z - 0.5) * box.z + cos(a * 1.3 + UV2.x * 50.0) * 0.3);
	float w = a * (3.0 + 4.0 * UV2.y) + r.x * 20.0; vec3 x = vec3(cos(w), 0.3 * sin(w), sin(w)); vec3 y = normalize(cross(x, vec3(sin(w * 0.7), 0.4, cos(w * 0.7)))); vec2 u = UV * 2.0 - 1.0;
	float on = step(born, t); VERTEX = p + (x * u.x * 0.030 + y * u.y * 0.045) * on;
	float h = fract(UV2.x * 7.0 + UV2.y * 3.0) * 5.0; col = h < 1.0 ? vec3(0.85, 0.60, 0.10) : (h < 2.0 ? vec3(0.80, 0.08, 0.10) : (h < 3.0 ? vec3(0.85) : (h < 4.0 ? vec3(0.10, 0.30, 0.75) : vec3(0.90, 0.35, 0.55)))); col *= light * (0.75 + 0.25 * abs(sin(w)));
}
void fragment() { ALBEDO = col; }
