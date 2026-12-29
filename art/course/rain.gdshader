shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// 只有一次繪製：每條雨絲的位置由頂點著色器算出，在鏡頭附近的方塊內循環
uniform vec3 center; uniform vec3 shift; uniform vec3 rel; uniform vec3 box = vec3(26.0, 15.0, 26.0);
uniform float amount = 0.0; uniform vec3 tint : source_color = vec3(0.8, 0.85, 0.9);
varying float a;
void vertex() {
	vec3 p = center + (fract(VERTEX + shift) - 0.5) * box;
	vec3 to = p - CAMERA_POSITION_WORLD; float d = length(to);
	vec3 dir = rel * 0.020; vec3 side = normalize(cross(dir, to)) * (0.0028 + 0.00055 * d);
	p += dir * (UV.y - 0.5) + side * (UV.x * 2.0 - 1.0);
	a = smoothstep(0.6, 2.5, d) * (1.0 - smoothstep(10.0, 21.0, d)) * step(UV2.x, amount);
	VERTEX = p; POSITION = a > 0.0 ? PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0) : vec4(2.0, 2.0, 2.0, 1.0);
}
void fragment() { ALBEDO = tint; ALPHA = a * 0.44 * (1.0 - abs(UV.x * 2.0 - 1.0)) * smoothstep(0.0, 0.3, UV.y) * smoothstep(1.0, 0.7, UV.y); }
