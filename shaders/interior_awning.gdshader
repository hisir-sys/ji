shader_type spatial;
render_mode cull_disabled;
// Striped canvas awning. Metre-scale from local vertex position: stripes run across x on the
// sloping canopy and valance, with gentle cloth fold shading and a sun-faded weave.
uniform vec3 color_a : source_color = vec3(0.62, 0.2, 0.14);
uniform vec3 color_b : source_color = vec3(0.93, 0.88, 0.72);
uniform float stripe_w = 0.26;
uniform float plain = 0.0;
uniform float seed = 0.0;
uniform float valance = 0.0;

varying vec3 lpos;

float hash2(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), f.x), mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	lpos = VERTEX;
	// a slack canopy sags a little between its attachment points
	float sag = sin(clamp((VERTEX.x + 1.0) * 0.5, 0.0, 1.0) * PI);
	VERTEX.y -= sag * 0.035 * (1.0 - valance) * (1.0 - plain);
	VERTEX.z += sin(VERTEX.x * 9.0 + seed) * 0.012 * (1.0 - valance) * (1.0 - plain);
}

void fragment() {
	vec2 px = max(fwidth(lpos.xz), vec2(0.0015));
	float stripe = fract(lpos.x / (stripe_w * 2.0) + seed * 0.13);
	float is_b = smoothstep(0.485, 0.515, stripe) - smoothstep(0.985, 1.015, stripe);
	is_b = mix(is_b, (stripe > 0.5 ? 1.0 : 0.0), clamp(px.x * 14.0, 0.0, 1.0));
	vec3 col = mix(color_a, color_b, is_b * (1.0 - plain));
	float weave = noise2(vec2(lpos.x * 95.0, lpos.z * 95.0)) * 0.6 + noise2(vec2(lpos.x * 22.0, lpos.z * 22.0)) * 0.4;
	// cloth folds: soft alternating shading down the slope, slightly irregular
	float fold = 0.5 + 0.5 * sin(lpos.x * 24.0 + sin(lpos.x * 5.0 + seed) * 1.3);
	col *= 0.88 + 0.16 * fold;
	col *= 0.9 + 0.16 * weave;
	// valance sits in the shade of the canopy and darkens toward its scalloped hem
	float hem = valance > 0.5 ? smoothstep(-0.3, 0.1, lpos.y) * 0.5 : 0.0;
	col *= 0.84 + hem * 0.3;
	col *= 0.9 + 0.16 * noise2(vec2(lpos.x * 2.2, lpos.z * 2.2) + seed);
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	ALBEDO = col;
	BACKLIGHT = col * 0.55;
	ROUGHNESS = 0.9;
	SPECULAR = 0.15;
}
