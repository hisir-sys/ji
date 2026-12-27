shader_type spatial;
render_mode cull_back;
// Metallic paint: sparkling flakes under a glossy clear coat. COLOR is the paint colour of this car.
varying vec3 local;

void vertex() {
	local = VERTEX;
}

vec3 hash3(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.xxy + p.yxx) * p.zyx);
}

void fragment() {
	float near = 1.0 - smoothstep(3.0, 14.0, length(VERTEX));
	vec3 flake = hash3(floor(local * 260.0));
	// flakes tilt a little each way, so they flash as the camera moves
	NORMAL = normalize(NORMAL + (flake - 0.5) * 0.2 * near);
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = COLOR.rgb * (0.75 + 0.25 * facing) * (1.0 + (flake.x - 0.5) * 0.14 * near);
	METALLIC = 0.65;
	ROUGHNESS = 0.3;
	CLEARCOAT = 1.0;
	CLEARCOAT_ROUGHNESS = 0.03;
}
