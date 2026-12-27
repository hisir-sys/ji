shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Steam rising from a vent in the road: soft puffs that swell, drift downwind and thin out.
global uniform float night_amount;

varying flat float age;
varying flat float seed;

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
	float wisps = noise(UV * 4.0 + seed * 19.0 + TIME * 0.4) * 0.65 + noise(UV * 9.0 - TIME * 0.7) * 0.35;
	float soft = smoothstep(1.0, 0.15, length(c) + (wisps - 0.5) * 0.9);
	ALBEDO = mix(vec3(0.85, 0.83, 0.8), vec3(0.2, 0.19, 0.22), night_amount);
	ALPHA = soft * wisps * 0.55 * smoothstep(0.0, 0.12, age) * (1.0 - age);
}
