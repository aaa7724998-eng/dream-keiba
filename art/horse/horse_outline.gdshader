shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;
// 馬的描邊，做法同 jockey_outline
uniform vec3 coat : source_color = vec3(0.30, 0.13, 0.05); uniform vec3 hair : source_color = vec3(0.03);
uniform bool bare = false;
uniform vec4 aura : source_color = vec4(0.0);
varying flat vec3 col;
void vertex() {
	int p = int(COLOR.r * 25.5 + 0.5); float d = -(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z; float w = clamp(d * 0.0010 / PROJECTION_MATRIX[1][1] * 2.2, 0.0005, 0.0060);
	if (p == 3 || p == 7) w = 0.0; else if (p >= 5) w *= 0.5;
	if (bare && (p == 4 || p == 6 || p == 8 || p == 5 && COLOR.b < 0.5)) { VERTEX = vec3(0.0, 1.0, 0.0); w = 0.0; }
	w *= 1.0 + 1.5 * aura.a; VERTEX += NORMAL * w; col = (p == 0 ? coat * 0.20 : (p == 2 ? hair * 0.25 : vec3(0.05))) + vec3(0.010, 0.007, 0.012);
}
void fragment() { ALBEDO = mix(col, aura.rgb, aura.a); }
