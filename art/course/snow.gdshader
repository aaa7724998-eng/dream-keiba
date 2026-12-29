shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// 雪花：與 rain.gdshader 同一套循環方塊，但慢慢飄、左右晃；鏡頭跟著馬跑時會拉成短絲
uniform vec3 center; uniform vec3 shift; uniform vec3 rel; uniform vec3 box = vec3(26.0, 15.0, 26.0);
uniform float clock = 0.0; uniform float amount = 0.0; uniform vec3 tint : source_color = vec3(0.95);
varying float a;
void vertex() {
	vec3 p = center + (fract(VERTEX + shift) - 0.5) * box; float r = UV2.y * 6.28;
	p += vec3(sin(clock * 1.3 + r), 0.0, cos(clock * 1.1 + r * 1.7)) * 0.22;
	vec3 to = p - CAMERA_POSITION_WORLD; float d = length(to); vec3 v = to / max(d, 0.01);
	float size = mix(0.010, 0.024, UV2.y) + 0.0011 * d;
	vec3 along = rel - v * dot(rel, v); float len = length(along); vec3 y = along / max(len, 0.01); vec3 x = normalize(cross(y, v));
	p += x * (UV.x * 2.0 - 1.0) * size + y * (UV.y * 2.0 - 1.0) * (size + len * 0.006);
	a = smoothstep(0.8, 3.0, d) * (1.0 - smoothstep(10.0, 13.0, abs(p.x - center.x))) * (1.0 - smoothstep(10.0, 13.0, abs(p.z - center.z))) * step(UV2.x, amount);
	VERTEX = p; POSITION = a > 0.0 ? PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0) : vec4(2.0, 2.0, 2.0, 1.0);
}
void fragment() { vec2 u = UV * 2.0 - 1.0; ALBEDO = tint; ALPHA = a * 0.85 * (1.0 - smoothstep(0.35, 1.0, length(u))); }
