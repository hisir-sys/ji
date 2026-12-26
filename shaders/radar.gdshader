shader_type canvas_item;
// Turns the colour map into a clean light map: pale land, blue water, soft green parks.
void fragment() {
	vec3 c = texture(TEXTURE, UV).rgb;
	float water = smoothstep(0.03, 0.09, c.b - c.r) * step(c.r, 0.4);
	float park = smoothstep(0.02, 0.1, c.g - max(c.r * 0.93, c.b));
	float luma = dot(c, vec3(0.3, 0.6, 0.1));
	vec3 land = vec3(0.74, 0.75, 0.77) + (luma - 0.55) * 0.08;
	vec3 col = mix(land, vec3(0.66, 0.74, 0.62), park);
	col = mix(col, vec3(0.55, 0.67, 0.78), water);
	COLOR = vec4(col, 1.0);
}
