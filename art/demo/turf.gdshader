shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
// 測試用草地：10 m 一條的割草紋 + 1 m 細紋，方便看滑步
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }
void fragment() {
	float st = step(0.5, fract(wp.z / 20.0));
	vec2 cell = floor(wp.xz * 9.0); float fade = clamp(1.0 - length(wp - CAMERA_POSITION_WORLD) / 28.0, 0.0, 1.0);
	float n = (hash(cell) - 0.5) * 0.35 * fade;
	vec3 c = mix(vec3(0.075, 0.17, 0.035), vec3(0.10, 0.215, 0.045), st) * (1.0 + n);
	c *= 1.0 - 0.10 * step(0.96, fract(wp.z)) * fade;
	ALBEDO = c;
}
