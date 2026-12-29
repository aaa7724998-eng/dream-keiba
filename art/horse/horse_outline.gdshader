shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;
// 馬的描邊，做法同 jockey_outline
uniform vec3 coat : source_color = vec3(0.30, 0.13, 0.05); uniform vec3 hair : source_color = vec3(0.03);
varying flat vec3 col;
void vertex() {
	int p = int(COLOR.r * 25.5 + 0.5); float d = -(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z; float w = clamp(d * 0.0010 / PROJECTION_MATRIX[1][1] * 2.2, 0.0005, 0.0060);
	if (p == 3 || p == 7) w = 0.0; else if (p >= 5) w *= 0.5;
	VERTEX += NORMAL * w; col = (p == 0 ? coat * 0.20 : (p == 2 ? hair * 0.25 : vec3(0.05))) + vec3(0.010, 0.007, 0.012);
}
void fragment() { ALBEDO = col; }
