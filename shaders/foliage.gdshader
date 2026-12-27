shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;
uniform sampler2D leaf : source_color, filter_linear_mipmap_anisotropic;
uniform float sway = 0.04;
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
	ALBEDO = mix(vec3(dot(green, vec3(0.3, 0.6, 0.1))), green, 0.72) * vec3(0.95, 0.9, 0.85);
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.4;
	ROUGHNESS = 0.85;
	SPECULAR = 0.15;
	BACKLIGHT = vec3(0.25, 0.3, 0.1);
	// lit from both sides as if the normal pointed outwards from the crown
	NORMAL = normalize(FRONT_FACING ? NORMAL : -NORMAL);
}
