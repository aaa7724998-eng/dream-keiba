shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled;
// 樹與樹籬。頂點色 rgb = 顏色與明暗，a = 隨風擺動量；INSTANCE_CUSTOM.r = 每棵的亂數
uniform sampler2D tex : filter_linear_mipmap, repeat_enable;
uniform float wet = 0.0;
uniform float wind = 0.3;
uniform vec2 wind_v = vec2(0.0);      // 風向與風力（世界座標，10 m/s 為 1）
uniform float clock = 0.0;
uniform float night = 0.0; uniform float snow = 0.0;
varying float up; varying vec3 op; varying float rnd;
void vertex() {
	rnd = INSTANCE_CUSTOM.r; op = VERTEX; up = NORMAL.y;
	VERTEX.xz += COLOR.a * wind * 0.16 * vec2(sin(clock * 1.7 + rnd * 40.0 + VERTEX.y * 0.5), cos(clock * 1.3 + rnd * 23.0));
	vec3 w = vec3(wind_v.x, 0.0, wind_v.y) * COLOR.a * (0.42 + 0.20 * sin(clock * 2.3 + rnd * 30.0 + dot(MODEL_MATRIX[3].xz, vec2(0.05))));      // 往下風處彎
	mat3 b = mat3(MODEL_MATRIX); VERTEX += (w * b) / dot(b[0], b[0]);
}
void fragment() {
	vec3 a = texture(tex, (op.xy + op.zz * vec2(0.7, 0.3)) * 0.22).rgb;
	float leaf = step(0.02, COLOR.a);
	vec3 c = COLOR.rgb * mix(1.0, 0.55 + 0.9 * a.b, leaf); c *= mix(vec3(1.0), mix(vec3(0.86, 0.95, 0.8), vec3(1.22, 1.08, 0.9), rnd), leaf);
	c = mix(c, vec3(0.49, 0.505, 0.535) * 1.1, snow * leaf * smoothstep(0.10, 0.70, up + (a.b - 0.5) * 0.9));
	ALBEDO = c * (1.0 - 0.30 * wet * (1.0 - snow)) * mix(1.0, 0.16, night); ROUGHNESS = 1.0;
}
