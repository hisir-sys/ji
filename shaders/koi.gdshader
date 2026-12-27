shader_type spatial;
render_mode cull_disabled;
// Koi: the body bends in a wave that grows towards the tail; every fish gets its own white, orange and
// black pattern. INSTANCE_CUSTOM: x swimming phase, y pattern.
uniform float level = 0.0;

varying flat float kind;
varying flat float pattern_seed;
varying float fin;

void vertex() {
	float phase = INSTANCE_CUSTOM.x;
	pattern_seed = INSTANCE_CUSTOM.y;
	kind = floor(fract(INSTANCE_CUSTOM.y * 7.31) * 5.0);
	fin = 1.0 - COLOR.a;
	float along = clamp(0.5 - VERTEX.z, 0.0, 1.2);
	VERTEX.x += sin(phase - along * 5.2) * 0.085 * along * along + sin(phase) * 0.008;
	// fins ripple a little on their own
	VERTEX.y += fin * sin(phase * 1.7 + VERTEX.x * 30.0) * 0.012;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float blotch(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 p = vec2(UV.x * 5.0, cos(UV.y * 6.2831) * 1.6) + pattern_seed * 91.0;
	float patch_ = blotch(p) * 0.7 + blotch(p * 2.3) * 0.3;
	float spot = blotch(p * 2.0 + 17.0);
	vec3 white = vec3(0.82, 0.78, 0.7);
	vec3 orange = vec3(0.9, 0.22, 0.015);
	vec3 black = vec3(0.018, 0.016, 0.02);
	vec3 skin = mix(white, orange, smoothstep(0.5, 0.56, patch_));
	if (kind == 1.0) skin = mix(skin, black, smoothstep(0.68, 0.73, spot));                   // three colours
	if (kind == 2.0) skin = vec3(0.85, 0.52, 0.06);                                            // gold
	if (kind == 3.0) skin = mix(black, mix(orange, white, step(0.6, spot)), smoothstep(0.46, 0.52, patch_));
	if (kind == 4.0) skin = mix(orange, vec3(0.95, 0.4, 0.04), spot);
	// scales
	vec2 sc = vec2(UV.x * 34.0, UV.y * 22.0);
	sc.x += mod(floor(sc.y), 2.0) * 0.5;
	float scale = smoothstep(0.25, 0.6, distance(fract(sc), vec2(0.3, 0.5)));
	skin *= mix(1.0 - scale * 0.14, 1.0, fin);
	// darker along the back seen from above, fins thin and pale
	skin = mix(skin, mix(skin, white, 0.35), fin);
	float eye = step(distance(vec2(UV.x, abs(fract(UV.y + 0.25) - 0.5)), vec2(0.075, 0.5 - 0.36)), 0.016);
	ALBEDO = mix(skin, black, eye * (1.0 - fin));
	ROUGHNESS = 0.28;
	METALLIC = kind == 2.0 ? 0.5 : 0.05;
	BACKLIGHT = skin * fin * 0.7;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
}
