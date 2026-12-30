shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;
// 牽馬人員與合照的描邊，做法同 jockey_outline
#include "crowd_parts.gdshaderinc"
varying flat vec3 col;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz; vec4 c = INSTANCE_CUSTOM; int part = int(UV2.x + 0.5) / 8 % 16; people(VERTEX, NORMAL, UV2, o, c, people_pose(o, c));
	float d = -(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z; if (VERTEX != vec3(0.0)) VERTEX += NORMAL * clamp(d * 0.0010 / PROJECTION_MATRIX[1][1] * 2.0, 0.0004, 0.0050) * (part == 4 || part == 5 ? 0.7 : 1.0);
	col = part == 4 || part == 5 ? skin_of(c.g) * vec3(0.40, 0.18, 0.15) : (part == 6 ? hair_of(look_of(c), c.r) * 0.3 : (part <= 1 ? COLOR.rgb * 0.22 : vec3(0.02, 0.017, 0.022)));
}
void fragment() { ALBEDO = col; }
