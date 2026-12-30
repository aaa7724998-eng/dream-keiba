shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;
// 描邊：背面沿法線外擴，粗細隨距離調整，畫面上約等寬；顏色取該部位的深色
#include "jockey_parts.gdshaderinc"
uniform vec3 skin : source_color = vec3(0.96, 0.78, 0.67); uniform vec3 hair : source_color = vec3(0.03);
uniform vec3 silk : source_color = vec3(0.8, 0.1, 0.1); uniform vec3 cap : source_color = vec3(0.9);
uniform vec4 aura : source_color = vec4(0.0);      // 勢頭的顏色與強度
varying flat vec3 col;
void vertex() {
	int p = int(COLOR.r * 25.5 + 0.5); VERTEX = place(VERTEX, p, UV, NORMAL, TANGENT, BINORMAL, COLOR.g, COLOR.b);
	float d = -(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z; float w = clamp(d * 0.0010 / PROJECTION_MATRIX[1][1] * 2.2, 0.0004, 0.0045);
	if (p == 6 || p == 10 || p == 11 || p == 12 || p == 17 || p == 20) w *= 0.5;
	if (p == 9 || p == 13 || p == 14 || p == 22) w *= 0.8; if (p == 18 || p == 16) w *= 0.35; if (p == 19) w *= 0.7; if (p == 9 && COLOR.g > 0.5) w = 0.0;      // 下巴底面不描，否則會在脖子上留下虛線
	w *= 1.0 + 1.5 * aura.a;
	if (VERTEX != vec3(0.0, 1.0, 0.0)) VERTEX += NORMAL * w;
	vec3 c = p == 4 || p == 9 ? skin * vec3(0.42, 0.20, 0.17) : (p >= 13 && p <= 15 || p == 22 ? hair * 0.22 : (p == 5 ? cap * 0.28 : (p <= 1 || p == 18 || p == 21 || p == 23 || p == 24 ? silk * 0.24 : vec3(0.12, 0.10, 0.13)))); col = c + vec3(0.012, 0.008, 0.012);
}
void fragment() { ALBEDO = mix(col, aura.rgb, aura.a); }
