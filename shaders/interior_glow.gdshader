shader_type spatial;
render_mode cull_back, unshaded;
// Emissive lamp / bulb / diffuser / neon backing. Energy blends up after dark.
uniform vec3 albedo_color : source_color = vec3(0.3, 0.28, 0.24);
uniform vec3 emission_color : source_color = vec3(1.0, 0.85, 0.62);
uniform float day_energy = 1.8;
uniform float night_energy = 3.0;
uniform float pulse = 0.0;

global uniform float night_amount;

void fragment() {
	float e = mix(day_energy, night_energy, clamp(night_amount, 0.0, 1.0));
	if (pulse > 0.0) {
		e *= 1.0 + pulse * sin(TIME * 2.1 + UV.x * 6.0) * 0.08;
	}
	ALBEDO = albedo_color * 0.15 + emission_color * e;
	ROUGHNESS = 0.35;
}
