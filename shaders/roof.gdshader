shader_type spatial;
render_mode cull_back;
// Roofs: gravel / tar on flat roofs, shingles and tiles on pitched ones. UV = metres, COLOR = roof colour,
// UV2.x = texture layer.
uniform sampler2DArray ground_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray ground_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float layer_luma[9];

global uniform float wetness;

void fragment() {
	int li = int(UV2.x + 0.5);
	vec3 tex = texture(ground_color, vec3(UV / 3.0, UV2.x)).rgb;
	float luma = dot(tex, vec3(0.2126, 0.7152, 0.0722)) / max(layer_luma[li], 0.02);
	vec3 paint = COLOR.rgb * COLOR.rgb * (COLOR.rgb * 0.3 + 0.7);
	float patch_tone = texture(ground_color, vec3(UV / 41.0, 1.0)).r / max(layer_luma[1], 0.02);
	vec3 roof_col = paint * mix(1.0, luma, 0.6) * mix(1.0, patch_tone, 0.35);
	// rain: wet roofs darken and turn glossy
	float wet_f = clamp((wetness - 0.12) / 0.88, 0.0, 1.0);
	ALBEDO = roof_col * mix(1.0, 0.68, wet_f);
	NORMAL_MAP = texture(ground_normal, vec3(UV / 3.0, UV2.x)).rgb;
	ROUGHNESS = mix(0.92, 0.2, wet_f);
	SPECULAR = mix(0.2, 0.55, wet_f);
}
