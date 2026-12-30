shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// 聚光燈光錐：UV.y 0 燈口到 1 地面，邊緣柔和
uniform vec3 color : source_color = vec3(1.0, 0.86, 0.62); uniform float power = 1.0;
void fragment() { float rim = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 2.2); ALBEDO = color * rim * (1.0 - UV.y) * (1.0 - 0.6 * UV.y) * 0.30 * power; }
