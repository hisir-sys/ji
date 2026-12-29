shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Steam rising from a vent in the road: soft puffs that swell, billow, drift downwind and thin out.
global uniform float night_amount;

varying flat float age;
varying flat float seed;
varying flat float dist;

void vertex() {
	seed = fract(float(INSTANCE_ID) * 0.6180339);
	age = fract(TIME * (0.14 + 0.05 * seed) + float(INSTANCE_ID) * 0.0417);
	vec3 vent = MODEL_MATRIX[3].xyz;
	vec3 at = vent + vec3(sin(seed * 40.0) * 0.3 + age * age * 2.6, 0.1 + age * 4.5, cos(seed * 23.0) * 0.3 + age * age * 1.2);
	float size = 0.35 + age * 1.8;
	float turn = seed * 6.28 + TIME * (seed - 0.5) * 0.5;
	vec2 corner = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * VERTEX.xy * size;
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec3 up = INV_VIEW_MATRIX[1].xyz;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at + right * corner.x + up * corner.y, 1.0);
	dist = -(VIEW_MATRIX * vec4(at, 1.0)).z;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 c = UV * 2.0 - 1.0;
	float r = length(c);
	vec2 drift = vec2(TIME * 0.11, -TIME * 0.07) + seed * 13.0;
	// three slowly churning lobes make the puff billow instead of sitting as a flat disc
	vec2 l1 = vec2(sin(TIME * 0.43 + seed * 17.0), cos(TIME * 0.31 + seed * 9.0)) * 0.22;
	vec2 l2 = vec2(cos(TIME * 0.37 + seed * 23.0), sin(TIME * 0.47 + seed * 5.0)) * 0.26;
	vec2 d1 = c - l1;
	vec2 d2 = c - l2;
	float lobes = exp(-dot(d1, d1) * 3.6) * 0.55 + exp(-dot(d2, d2) * 4.2) * 0.45 + exp(-dot(c, c) * 2.4) * 0.5;
	// curling wisps: a warped three-octave noise tears holes in the silhouette
	vec2 w = vec2(noise(c * 1.7 + drift + 3.1), noise(c * 1.7 - drift * 0.8 + seed * 5.0 + 11.7)) - 0.5;
	vec2 q = c + w * 0.6;
	float wisps = noise(q * 2.1 + drift * 1.7 + seed * 29.0) * 0.55 + noise(q * 4.3 - drift * 1.3 + seed * 7.0) * 0.3 + noise(q * 8.1 + drift * 2.1) * 0.15;
	float body = smoothstep(1.02, 0.18, r + (wisps - 0.5) * 0.85);
	float dens = smoothstep(0.05, 0.7, clamp(lobes * body * (0.45 + 0.85 * wisps), 0.0, 1.2));

	// soft self-shadowing: a bulging quad normal, sun from the upper right, dense cores and low smoke stay grey
	vec3 nrm = normalize(vec3(c * 0.9, sqrt(max(1.0 - r * r * 0.7, 0.06))));
	float ndl = clamp(dot(nrm, normalize(vec3(0.45, 0.72, 0.52))) * 0.5 + 0.5, 0.0, 1.0);
	float low = clamp(c.y * 0.5 + 0.5, 0.0, 1.0);
	float core = smoothstep(0.5, 1.0, dens);
	float shade = mix(0.34, 1.04, ndl * (0.5 + 0.5 * low)) * mix(1.0, 0.7, core);
	shade *= mix(0.92, 0.7, smoothstep(0.45, 1.0, age));
	// warm sunlit rim where the puffs thin out toward the light
	float rim = pow(clamp(dot(normalize(c + 1e-4), vec2(0.47, 0.88)), 0.0, 1.0), 2.0) * smoothstep(0.2, 0.95, r);
	vec3 day_col = mix(vec3(0.4, 0.43, 0.5), vec3(0.94, 0.92, 0.88), clamp(shade, 0.0, 1.0)) + vec3(1.0, 0.84, 0.62) * rim * 0.25;
	// at night the smoke is lit cool from the sky and warm from the street lamps below
	vec3 night_col = mix(vec3(0.045, 0.055, 0.08), vec3(0.3, 0.33, 0.4), clamp(shade, 0.0, 1.0)) + vec3(1.0, 0.56, 0.26) * (1.0 - low) * 0.28;
	ALBEDO = mix(day_col, night_col, night_amount);

	float life = smoothstep(0.0, 0.14, age) * (1.0 - smoothstep(0.5, 1.0, age));
	float near_fade = smoothstep(0.4, 2.6, dist);
	float far_fade = 1.0 - smoothstep(120.0, 215.0, dist);
	ALPHA = dens * 0.5 * life * near_fade * far_fade;
	EMISSION = (vec3(1.0, 0.82, 0.6) * rim * 0.12 * (1.0 - night_amount) + vec3(1.0, 0.56, 0.26) * (1.0 - low) * 0.07 * night_amount) * dens;
}
