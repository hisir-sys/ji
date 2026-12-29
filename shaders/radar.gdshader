shader_type canvas_item;
// GTA V-style map palette: light warm-grey land, muted sage-green parks, desaturated steel-blue water.

vec3 grade(vec3 c) {
	float water = smoothstep(0.025, 0.085, c.b - c.r) * (1.0 - smoothstep(0.34, 0.46, c.r));
	float park = smoothstep(0.025, 0.095, c.g - max(c.r * 0.93, c.b));
	float luma = dot(c, vec3(0.3, 0.6, 0.1));
	float shade = (luma - 0.55) * 0.11;
	vec3 land = vec3(0.752, 0.742, 0.716) + shade;
	vec3 green = vec3(0.628, 0.694, 0.590) + shade * 0.7;
	vec3 sea = vec3(0.470, 0.566, 0.640) + (luma - 0.30) * 0.10;
	vec3 col = mix(land, green, park);
	col = mix(col, sea, water);
	col = (col - 0.5) * 1.05 + 0.5;
	return clamp(col, 0.0, 1.0);
}

void fragment() {
	COLOR = vec4(grade(texture(TEXTURE, UV).rgb), 1.0);
}
