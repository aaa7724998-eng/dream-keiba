shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// 貼地飄動的霧團：鏡頭前方方塊內循環的大片軟邊面，底邊與近處都淡出，不會切出硬邊
uniform sampler2D tex : filter_linear_mipmap, repeat_enable;
uniform vec3 center; uniform vec3 drift; uniform float amount = 0.0; uniform vec3 tint : source_color = vec3(0.8);
varying float a; varying vec2 o;
void vertex() {
	vec3 box = vec3(64.0, 1.0, 64.0); vec3 p = center + (fract(VERTEX + (drift - center) / box) - 0.5) * box; vec3 to = p - CAMERA_POSITION_WORLD; to.y = 0.0; float d = length(to); vec3 x = normalize(cross(to, vec3(0.0, 1.0, 0.0)));
	float w = 8.0 + 7.0 * UV2.x; float h = 2.0 + 2.2 * UV2.y; p.y = center.y + 0.05 + (1.0 - UV.y) * h; p += x * (UV.x - 0.5) * 2.0 * w; o = UV2 * 7.0;
	vec3 e = abs(p - center) / 32.0; a = amount * smoothstep(5.0, 14.0, d) * (1.0 - smoothstep(26.0, 44.0, d));
	VERTEX = p; POSITION = a > 0.0 ? PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0) : vec4(2.0, 2.0, 2.0, 1.0);
}
void fragment() {
	float n = texture(tex, UV * vec2(0.42, 0.10) + o).g; vec2 u = vec2(abs(UV.x * 2.0 - 1.0), UV.y);
	ALBEDO = tint; ALPHA = a * 0.62 * smoothstep(0.30, 0.75, n) * (1.0 - smoothstep(0.35, 1.0, u.x)) * smoothstep(0.0, 0.55, u.y) * smoothstep(1.0, 0.78, u.y);
}
