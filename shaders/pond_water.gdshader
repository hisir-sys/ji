shader_type spatial;
render_mode cull_back, depth_draw_always, shadows_disabled;
// Clear pond water: what lies below is bent by the ripples and fades into green with depth; the sky and
// the garden are reflected more the flatter you look across it.
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
// the depth of the pond is known, so it is passed in rather than read from the depth buffer (which is empty
// in front of transparent surfaces when multisampling is on)
uniform sampler2D depth_map : filter_linear, repeat_disable;
uniform vec2 map_from;
uniform vec2 map_size;
uniform float level = 0.0;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec2 slope(vec2 p, float t) {
	vec2 s = vec2(0.0);
	s += vec2(0.8, 0.6) * cos(dot(p, vec2(0.8, 0.6)) * 4.3 + t * 2.1) * 0.014;
	s += vec2(-0.5, 0.87) * cos(dot(p, vec2(-0.5, 0.87)) * 7.1 + t * 2.9) * 0.012;
	s += vec2(0.2, -0.98) * cos(dot(p, vec2(0.2, -0.98)) * 11.7 + t * 3.7) * 0.008;
	s += vec2(-0.96, -0.28) * cos(dot(p, vec2(-0.96, -0.28)) * 2.2 + t * 1.3) * 0.012;
	return s;
}

void fragment() {
	vec2 s = slope(wpos.xz, TIME) * (1.0 - smoothstep(12.0, 70.0, -VERTEX.z) * 0.7);
	NORMAL = normalize((VIEW_MATRIX * vec4(-s.x, 1.0, -s.y, 0.0)).xyz);
	float deep = max(texture(depth_map, (wpos.xz - map_from) / map_size).r, 0.0);
	// how far the eye looks through the water: farther the flatter the view (bent steeper by refraction)
	vec3 to_eye = normalize(INV_VIEW_MATRIX[3].xyz - wpos);
	float down = sqrt(1.0 - (1.0 - to_eye.y * to_eye.y) / (1.33 * 1.33));
	float path = deep / max(down, 0.3);
	// refraction: shift the look-up with the ripple, less in the shallows
	vec2 uv = SCREEN_UV + s * clamp(deep, 0.0, 1.0) * 0.6 / max(-VERTEX.z * 0.25, 1.0);
	vec3 below = textureLod(screen_tex, uv, 0.0).rgb;
	vec3 through = exp(-path * vec3(0.34, 0.13, 0.2));
	vec3 murk = vec3(0.02, 0.065, 0.04);
	vec3 body = below * through + murk * (1.0 - through);
	float fresnel = 0.02 + 0.98 * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 5.0);
	// the water fades out where it meets the shore
	float edge = smoothstep(0.0, 0.08, deep);
	ALBEDO = vec3(0.0);
	EMISSION = mix(below, body * (1.0 - fresnel), edge);
	ROUGHNESS = mix(1.0, 0.03, edge);
	SPECULAR = 0.5 * edge;
}
