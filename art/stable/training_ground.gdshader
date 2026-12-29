shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
// 訓練場地面。UV = 平面公尺座標；馬道沿 Z，中心 x = center、半寬 half_w
uniform sampler2D tex : filter_linear_mipmap, repeat_enable;
uniform int surface = 0;             // 0 草 1 沙 2 木屑
uniform float bend = 0.0;            // 大於 0：馬道是半徑 bend 的圓，圓心在 (bend, 0)
uniform float half_w = 4.0; uniform float center = 0.0; uniform float near_z = -500.0; uniform float far_z = 500.0;
varying vec2 p;
void vertex() { p = UV; }
void fragment() {
	vec3 a = texture(tex, p * 0.62).rgb; vec3 b = texture(tex, p.yx * 0.0173).rgb; vec3 c = texture(tex, p * 0.113).rgb; float near = 1.0 - smoothstep(10.0, 45.0, length(VERTEX));
	float blade = mix(1.0, 0.62 + 0.80 * a.r, 0.35 + 0.65 * near);
	vec3 grass = mix(vec3(0.078, 0.140, 0.030), vec3(0.135, 0.185, 0.048), b.g * 0.7 + c.g * 0.3) * blade;
	vec3 t = surface == 1 ? mix(vec3(0.255, 0.185, 0.115), vec3(0.350, 0.262, 0.170), a.b * 0.6 + c.g * 0.4) : mix(vec3(0.235, 0.155, 0.095), vec3(0.400, 0.285, 0.185), a.b * 0.75 + c.g * 0.25);
	float lane = bend > 0.0 ? bend - length(p - vec2(bend, 0.0)) : p.x;
	float e = abs(lane - center) + (c.g - 0.5) * 0.5; float on = (1.0 - smoothstep(half_w - 0.1, half_w + 0.25, e)) * step(near_z, p.y) * step(p.y, far_z) * float(surface > 0);
	t *= mix(1.0, 0.90 + 0.12 * smoothstep(-0.3, 0.5, sin((lane - center) * 5.2)), near);      // 耙痕
	ALBEDO = mix(grass, t, on);
}
