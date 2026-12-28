shader_type spatial;
render_mode cull_disabled;
// Red paper lanterns: they sway on their string, let the sun through and glow after dark.
global uniform float night_amount;

varying flat float paper;

void vertex() {
	paper = COLOR.a;
	vec3 at = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float swing = sin(TIME * 1.7 + at.x * 1.3 + at.z * 0.9) * 0.09;
	VERTEX.z += -VERTEX.y * swing;
}

void fragment() {
	vec3 base = pow(COLOR.rgb, vec3(2.2));
	// bamboo ribs under the paper
	float ribs = mix(1.0, 0.7 + 0.3 * smoothstep(0.0, 0.35, abs(fract(UV.x * 16.0) - 0.5)), paper);
	ALBEDO = base * ribs;
	ROUGHNESS = mix(0.35, 0.7, paper);
	METALLIC = (1.0 - paper) * 0.6;
	BACKLIGHT = base * paper * 0.9;
	EMISSION = base * paper * ribs * (0.14 + 2.35 * night_amount);
}
