shader_type spatial;
render_mode cull_back;
// Distant ground: the 4 m colour map of the whole city (streets, roofs, parks).
uniform sampler2D city_map : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 extent;   // x0, z0, width, depth
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 c = texture(city_map, (wpos.xz - extent.xy) / extent.zw).rgb;
	float l = dot(c, vec3(0.2126, 0.7152, 0.0722));
	ALBEDO = max(mix(vec3(l), c, 1.25), vec3(0.0)) * 0.66;
	ROUGHNESS = 0.97;
	SPECULAR = 0.1;
}
