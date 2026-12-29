shader_type spatial;
render_mode cull_back;
// Metallic paint: two scales of sparkle flakes under a glassy clear coat. COLOR is the paint colour of this car.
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
	float near_f = 1.0 - smoothstep(1.5, 7.0, length(VERTEX));
	vec3 v = normalize(VIEW);
	// fine metallic dust plus slightly coarser, brighter flakes
	vec3 fine = hash3(floor(local * 260.0));
	vec3 coarse = hash3(floor(local * 72.0) + 19.0);

	// every flake tilts its own way, so cells flash one by one as the camera slides over the car
	vec3 tilt = ((fine - 0.5) * 0.085 + (coarse - 0.5) * 0.06) * near_f;
	// a hint of orange peel in the coat: slow micro wobble in the reflection
	vec2 peel = vec2(sin(local.x * 310.0 + local.y * 137.0 + local.z * 61.0), sin(local.y * 287.0 - local.z * 163.0 + local.x * 73.0));
	tilt += vec3(peel, 0.0) * 0.011 * (0.35 + 0.65 * near_f);
	vec3 n_paint = normalize(NORMAL + tilt);

	float facing = clamp(dot(n_paint, v), 0.0, 1.0);
	// view-dependent glint: flakes that happen to mirror the eye light up, more so toward glancing angles
	float glint = smoothstep(0.15, 0.9, dot(coarse * 2.0 - 1.0, v) * 0.5 + 0.5 + (1.0 - facing) * 0.3) * step(0.5, coarse.z) * near_f;
	float fine_glint = pow(clamp((fine.z - 0.35) * 1.6, 0.0, 1.0), 4.0) * pow(1.0 - facing, 1.5) * near_f;

	// paint is richest straight on and deepens toward the edges under the clear coat
	vec3 paint = COLOR.rgb * mix(0.66, 1.04, smoothstep(0.0, 0.8, facing));
	vec3 spark = mix(COLOR.rgb, vec3(1.0), 0.35);
	paint += spark * (glint * 0.16 + fine_glint * 0.10);

	NORMAL = n_paint;
	ALBEDO = paint;
	METALLIC = 0.72;
	ROUGHNESS = mix(0.34, 0.26, glint);
	SPECULAR = 0.55;
	CLEARCOAT = 1.0;
	CLEARCOAT_ROUGHNESS = 0.025;
	// a touch of edge sheen where the coat catches the sky at grazing angles
	RIM = 0.08 + 0.32 * pow(1.0 - facing, 3.0);
	RIM_TINT = 0.3;
}
