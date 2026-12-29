shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// 窗光光束（UV2.x = 0）與空中的浮塵（1）
uniform vec3 color : source_color = vec3(1.0, 0.86, 0.62); uniform float power = 1.0; uniform float clock = 0.0;
varying flat float mote; varying float k;
void vertex() {
	mote = UV2.x; k = 1.0;
	if (mote > 0.5) {      // 頂點 = 0 到 1 的亂數位置，法線.xy = 方塊角落
		vec3 p = VERTEX; float t = clock * 0.035; vec3 q = fract(p + vec3(0.05 * sin(clock * 0.2 + p.y * 9.0), -t * (0.4 + p.x), t * 0.6)); q = vec3(-2.3 + q.x * 3.6, 0.1 + q.y * 2.5, -2.6 + q.z * 4.6);
		k = smoothstep(0.0, 0.15, fract(p.y - t * (0.4 + p.x))) * (0.35 + 0.65 * sin(clock * (0.5 + p.z) + p.x * 40.0) * 0.5 + 0.3);
		VERTEX = q; vec4 v = MODELVIEW_MATRIX * vec4(q, 1.0); v.xy += NORMAL.xy * 0.008 * (0.6 + p.z); POSITION = PROJECTION_MATRIX * v;
	}
}
void fragment() {
	float a = mote > 0.5 ? smoothstep(1.0, 0.0, length(UV * 2.0 - 1.0)) * 0.8 * k : (1.0 - UV.y) * (1.0 - UV.y) * smoothstep(0.0, 0.18, UV.x) * smoothstep(1.0, 0.82, UV.x) * 0.30;
	ALBEDO = color * a * power;
}
