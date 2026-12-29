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
	vec4 t2 = textureLod(leaf, UV * 2.0 + vec2(0.37, 0.21), 0.0);      // finer look-up for veins and leaf edges
	vec3 green = t.rgb * COLOR.rgb * shade;
	// real leaves are duller and browner than a paint box green
	vec3 leaf_col = mix(vec3(dot(green, vec3(0.3, 0.6, 0.1))), green, colour_keep) * vec3(0.95, 0.9, 0.85) * gain;
	// every patch of leaf differs a little: some younger and yellower, some older and darker
	float v_id = fract(sin(dot(floor(UV * 40.0), vec2(127.1, 311.7))) * 43758.5453);
	leaf_col *= mix(vec3(0.84, 0.9, 0.86), vec3(1.1, 1.04, 0.8), v_id);
	// veins: where the fine pass is brighter than the broad one, the leaf shows its ribs
	float vein = clamp(dot(t2.rgb, vec3(0.3, 0.6, 0.1)) - dot(t.rgb, vec3(0.3, 0.6, 0.1)) + 0.5, 0.0, 1.0);
	leaf_col *= 0.9 + 0.2 * vein;
	// rain: wet leaves darken slightly and turn glossy
	float wet_f = clamp((wetness - 0.12) / 0.88, 0.0, 1.0);
	ALBEDO = leaf_col * mix(1.0, 0.82, wet_f);
	ALPHA = clamp(t.a * (0.88 + 0.24 * t2.a), 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = 0.4;
	ROUGHNESS = mix(0.85, 0.35, wet_f);
	SPECULAR = mix(0.15, 0.5, wet_f);
	// strong translucency: sunlight through a leaf comes out warm-green, and grows toward glancing angles
	float back = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.5);
	vec3 warm = vec3(0.78, 0.86, 0.32) * (0.35 + 0.65 * dot(leaf_col, vec3(0.3, 0.6, 0.1)));
	BACKLIGHT = mix(through, warm, 0.55) * (0.78 + 0.72 * back) * mix(0.85, 1.12, v_id) * (1.0 + 0.15 * wet_f);
	// lit from both sides as if the normal pointed outwards from the crown
	NORMAL = normalize(FRONT_FACING ? NORMAL : -NORMAL);
}
