shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// 末腳全開時拖在馬身後的火焰光條。UV.x 由前到後，UV2.x 為每條的亂數
uniform float power = 0.0; uniform float clock = 0.0;
varying float r;
void vertex() { r = UV2.x; }
void fragment() {
	float f = 0.55 + 0.45 * sin(UV.x * 9.0 - clock * (22.0 + 9.0 * r) + r * 40.0); float a = smoothstep(0.0, 0.10, UV.x) * pow(1.0 - UV.x, 1.6) * (1.0 - pow(abs(UV.y * 2.0 - 1.0), 2.0)) * f;
	ALBEDO = mix(vec3(1.0, 0.62, 0.16), vec3(1.0, 0.13, 0.02), clamp(UV.x * 1.5 + r * 0.3, 0.0, 1.0)); ALPHA = a * power * 0.95;
}
