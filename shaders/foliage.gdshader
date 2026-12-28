shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;
uniform sampler2D leaf : source_color, filter_linear_mipmap_anisotropic;
uniform float sway = 0.04;
uniform float colour_keep = 0.72;
uniform float gain = 1.0;
uniform vec3 through = vec3(0.25, 0.3, 0.1);
global uniform float wetness;
varying flat float shade;

void vertex() {
	shade = 0.85 + 0.3 * fract(float(INSTANCE_ID) * 0.6180339);
	vec3 w = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float t = TIME * 1.3 + w.x * 0.21 + w.z * 0.17;
	VERTEX.x += sin(t + VERTEX.y * 0.6) * sway * max(VERTEX.y - 2.0, 0.0) * 0.25;
}

void fragment() {
	vec4 t = texture(leaf, UV);
	vec3 green = t.rgb * COLOR.rgb * shade;
	// real leaves are duller and browner than a paint box green
	vec3 leaf_col = mix(vec3(dot(green, vec3(0.3, 0.6, 0.1))), green, colour_keep) * vec3(0.95, 0.9, 0.85) * gain;
	// rain: wet leaves darken slightly and turn glossy
	float wet_f = clamp((wetness - 0.12) / 0.88, 0.0, 1.0);
	ALBEDO = leaf_col * mix(1.0, 0.82, wet_f);
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.4;
	ROUGHNESS = mix(0.85, 0.35, wet_f);
	SPECULAR = mix(0.15, 0.5, wet_f);
	BACKLIGHT = through;
	// lit from both sides as if the normal pointed outwards from the crown
	NORMAL = normalize(FRONT_FACING ? NORMAL : -NORMAL);
}
