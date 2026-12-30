shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;
// Leaf cards for potted plants and window boxes. Shape is cut from a quad with alpha scissor,
// tinted per instance through the MultiMesh colour (COLOR), with a darker midrib and side veins.
uniform float shape_kind = 0.0;   // 0 pointed leaf, 1 round / broad leaf, 2 fern frond
uniform float vein_strength = 0.45;

void fragment() {
	vec2 uv = UV;
	float v = uv.y;
	float u = abs(uv.x - 0.5) * 2.0;
	float prof;
	if (shape_kind < 0.5) {
		prof = pow(sin(clamp(v, 0.0, 1.0) * PI), 0.72) * 0.94;
	} else if (shape_kind < 1.5) {
		prof = pow(sin(clamp(v, 0.0, 1.0) * PI), 0.45) * 1.05 * (0.9 + 0.1 * sin(v * 3.0));
	} else {
		// fern frond: serrated narrow profile
		prof = pow(sin(clamp(v, 0.0, 1.0) * PI), 0.55) * (0.55 + 0.35 * abs(sin(v * 38.0))) * 0.72;
	}
	float shape = step(u, prof) * step(uv.y, 0.995);
	if (shape < 0.5) {
		discard;
	}
	vec3 col = COLOR.rgb;
	// lengthwise gradient: slightly darker at the base, lighter toward the tip
	col *= 0.72 + 0.42 * smoothstep(0.0, 0.75, v);
	float rib = (1.0 - smoothstep(0.035, 0.09, u)) * 0.45;
	// chevron side veins
	float veins = pow(abs(sin((v * 9.0 - u * 2.4) * PI)), 12.0) * 0.3 * (1.0 - u * 0.4);
	float shade = 1.0 - (rib + veins) * vein_strength;
	col = mix(col, col * vec3(1.16, 1.14, 0.9), (1.0 - u) * 0.25 * smoothstep(0.1, 0.9, v));
	ALBEDO = col * shade;
	ROUGHNESS = mix(0.55, 0.32, smoothstep(0.2, 0.9, v));
	SPECULAR = 0.45;
	BACKLIGHT = col * 0.35;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
