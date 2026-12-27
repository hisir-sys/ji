shader_type spatial;
render_mode cull_back;
uniform sampler2D ripple : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D reflection : filter_linear, repeat_disable;
uniform float reflection_on = 0.0;
uniform vec3 deep : source_color = vec3(0.045, 0.13, 0.17);
uniform vec3 shallow : source_color = vec3(0.09, 0.22, 0.22);
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz;
	vec2 a = texture(ripple, p / 37.0 + vec2(TIME * 0.018, TIME * 0.011)).rg * 2.0 - 1.0;
	vec2 b = texture(ripple, p.yx / 11.0 + vec2(-TIME * 0.043, TIME * 0.029)).rg * 2.0 - 1.0;
	vec2 c = texture(ripple, p / 173.0 + vec2(TIME * 0.004, -TIME * 0.006)).rg * 2.0 - 1.0;
	float far = clamp(length(VERTEX) / 900.0, 0.0, 1.0);
	vec2 n = (a * 0.5 + b * 0.35 * (1.0 - far) + c * 0.6) * mix(1.0, 0.35, far);
	ALBEDO = mix(deep, shallow, clamp(c.x + 0.5, 0.0, 1.0) * 0.6);
	NORMAL_MAP = vec3(n * 0.5 + 0.5, 1.0);
	NORMAL_MAP_DEPTH = 0.8;
	ROUGHNESS = mix(0.06, 0.22, far);
	// planar reflection of the city and sky, stronger at a glancing angle (sea level only)
	float mirror = reflection_on * step(abs(wpos.y), 0.5);
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fresnel = 0.04 + 0.96 * pow(1.0 - facing, 4.0);
	vec2 uv = vec2(SCREEN_UV.x, 1.0 - SCREEN_UV.y) + n * mix(0.035, 0.012, far);
	EMISSION = texture(reflection, uv).rgb * fresnel * mirror;
	ALBEDO *= 1.0 - fresnel * mirror * 0.8;
	SPECULAR = mix(0.55, 0.12, mirror);
	METALLIC = 0.0;
}
