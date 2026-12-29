shader_type spatial;
render_mode cull_back;
uniform sampler2D ripple : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D reflection : filter_linear, repeat_disable;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform float reflection_on = 0.0;
uniform vec3 deep : source_color = vec3(0.045, 0.13, 0.17);
uniform vec3 shallow : source_color = vec3(0.09, 0.22, 0.22);
global uniform float night_amount;
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// eye-space depth (metres along the view axis) of whatever the depth buffer holds at this screen pixel
float view_depth(vec2 uv, mat4 inv_proj) {
	vec4 ndc = vec4(uv * 2.0 - 1.0, texture(depth_tex, uv).r, 1.0);
	vec4 v = inv_proj * ndc;
	return -v.z / max(v.w, 1e-5);
}

void fragment() {
	vec2 p = wpos.xz;
	vec2 a = texture(ripple, p / 37.0 + vec2(TIME * 0.018, TIME * 0.011)).rg * 2.0 - 1.0;
	vec2 b = texture(ripple, p.yx / 11.0 + vec2(-TIME * 0.043, TIME * 0.029)).rg * 2.0 - 1.0;
	vec2 c = texture(ripple, p / 173.0 + vec2(TIME * 0.004, -TIME * 0.006)).rg * 2.0 - 1.0;
	float far = clamp(length(VERTEX) / 900.0, 0.0, 1.0);
	vec2 n = (a * 0.5 + b * 0.35 * (1.0 - far) + c * 0.6) * mix(1.0, 0.35, far);
	vec3 body = mix(deep, shallow, clamp(c.x + 0.5, 0.0, 1.0) * 0.6);

	// planar reflection of the city and sky, stronger at a glancing angle (sea level only)
	float mirror = reflection_on * step(abs(wpos.y), 0.5);
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fresnel = 0.04 + 0.96 * pow(1.0 - facing, 4.0);
	vec2 uv = vec2(SCREEN_UV.x, 1.0 - SCREEN_UV.y) + n * mix(0.035, 0.012, far);
	vec3 refl = texture(reflection, uv).rgb;

	// refraction: bend the look at what lies under the surface with the ripples, less far away
	vec2 refr_uv = clamp(SCREEN_UV + vec2(n.x, -n.y) * mix(0.03, 0.004, far), vec2(0.001), vec2(0.999));
	float d_here = view_depth(SCREEN_UV, INV_PROJECTION_MATRIX);
	float d_refr = view_depth(refr_uv, INV_PROJECTION_MATRIX);
	// never pull in something that floats in front of the water: fall back to the straight look-up there
	float bend = 1.0 - smoothstep(0.12, 0.9, d_here - d_refr);
	vec3 behind = textureLod(screen_tex, mix(SCREEN_UV, refr_uv, bend), 0.0).rgb;
	// seen through the water body the scene takes on the water's tint; glancing angles reflect instead
	vec3 through = behind * mix(vec3(1.0), body * 3.0 + 0.04, 0.6) + body * 0.3;
	float see = 1.0 - fresnel;

	// a thin column of water behind this pixel means we are near a shore, a pier or a rock: pale foam
	float column = max(d_here + VERTEX.z, 0.0);
	float foam_n = clamp(b.y * 0.5 + 0.5 + c.x * 0.35, 0.0, 1.0);
	float shore = 1.0 - smoothstep(0.04, 0.55, column + foam_n * 0.3);
	float foam = smoothstep(0.25, 0.85, shore) * (1.0 - far * 0.7);
	vec3 water = mix(body, vec3(0.58, 0.64, 0.64), foam * 0.8);
	see *= 1.0 - foam * 0.55;

	// sun glitter: tiny moving facets on the fine ripples flash as they catch the light
	float g1 = texture(ripple, p * 0.43 + vec2(TIME * 0.071, TIME * 0.053)).r;
	float g2 = texture(ripple, p * 0.71 + vec2(-TIME * 0.062, TIME * 0.081)).g;
	float facet = smoothstep(0.62, 0.9, g1) * smoothstep(0.62, 0.9, 1.0 - g2);
	float glitter = facet * (0.25 + 0.75 * fresnel) * (1.0 - far * 0.75) * (1.0 - 0.9 * night_amount) * (1.0 - 0.6 * foam);

	ALBEDO = water * (1.0 - 0.45 * see) * (1.0 - fresnel * mirror * 0.8);
	NORMAL_MAP = vec3(n * 0.5 + 0.5, 1.0);
	NORMAL_MAP_DEPTH = 0.8;
	ROUGHNESS = mix(mix(0.06, 0.22, far), 0.55, foam * 0.8);
	SPECULAR = mix(0.55, 0.12, mirror);
	METALLIC = 0.0;
	EMISSION = refl * fresnel * mirror + through * see * 0.9 + vec3(1.0, 0.92, 0.78) * glitter * 0.45;
}
