shader_type spatial;
render_mode cull_back;
// Storefront exterior masonry. UVs are derived from model-space vertex position, so any BoxMesh
// gets true metre-scale brick / ashlar / painted plaster without needing hand-made UVs.
// style: 0 running-bond brick, 1 stone ashlar, 2 painted plaster.
uniform int style = 0;
uniform vec3 color_a : source_color = vec3(0.55, 0.22, 0.16);
uniform vec3 color_b : source_color = vec3(0.42, 0.16, 0.12);
uniform vec3 trim_color : source_color = vec3(0.78, 0.75, 0.68);
uniform vec3 grime_color : source_color = vec3(0.13, 0.11, 0.09);
uniform float seed = 0.0;
uniform float gloss = 0.0;

global uniform float wetness;

varying vec3 lpos;
varying vec3 lnrm;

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
	lnrm = NORMAL;
}

void fragment() {
	vec3 an = abs(lnrm);
	vec2 uv;
	if (an.x > 0.5) {
		uv = vec2(lpos.z, lpos.y + lpos.x * 0.0);
	} else if (an.y > 0.5) {
		uv = lpos.xz;
	} else {
		uv = vec2(lpos.x, lpos.y);
	}
	uv += vec2(seed * 1.37, seed * 0.61);
	vec2 px = max(fwidth(uv), vec2(0.0008));
	float n_lo = noise2(uv * 2.3 + seed);
	float n_mid = noise2(uv * 9.0 + seed * 2.0);
	float n_hi = noise2(uv * 41.0 + seed * 3.0);
	vec3 col;
	float rough = 0.86;
	float mortar = 0.0;
	float bevel = 0.0;
	float grain = 0.0;

	if (style == 2) {
		// painted plaster: soft trowel mottling, hairline cracks and damp stains
		float trowel = n_lo * 0.55 + n_mid * 0.45;
		col = mix(color_a, color_b, smoothstep(0.25, 0.8, trowel));
		col *= 0.9 + 0.2 * n_hi;
		float crack = smoothstep(0.035, 0.0, abs(n_mid - 0.5)) * smoothstep(0.55, 0.85, n_lo);
		col = mix(col, col * 0.55, crack * 0.55);
		rough = 0.8 - 0.1 * trowel;
	} else {
		vec2 size = style == 0 ? vec2(0.235, 0.074) : vec2(0.56, 0.26);
		float mw = style == 0 ? 0.011 : 0.008;
		float row = floor(uv.y / size.y);
		float fy = fract(uv.y / size.y);
		float xoff = style == 0 ? mod(row, 2.0) * 0.5 : hash2(vec2(row, seed)) * 0.7;
		float colx = floor(uv.x / size.x + xoff);
		float fx = fract(uv.x / size.x + xoff);
		vec2 id = vec2(colx, row);
		float r1 = hash2(id + seed * 13.0);
		float r2 = hash2(id + vec2(7.3, 2.1) + seed);
		vec3 tone = mix(color_a, color_b, r1);
		tone *= 0.82 + 0.34 * r2;
		// per-brick speckle and rounded, slightly chipped edges
		tone *= 0.9 + 0.22 * noise2(uv * 62.0 + id * 3.7);
		vec2 e = vec2(fx * size.x, fy * size.y);
		vec2 e2 = vec2((1.0 - fx) * size.x, (1.0 - fy) * size.y);
		float ed = min(min(e.x, e2.x), min(e.y, e2.y));
		float soft = style == 0 ? 0.012 : 0.009;
		float joint = 1.0 - smoothstep(mw * 0.55, mw * 0.55 + soft, ed);
		// chipped corners
		float chip = smoothstep(0.62, 0.95, noise2(uv * vec2(30.0, 55.0) + id * 9.0)) * smoothstep(0.035, 0.0, ed);
		mortar = clamp(joint + chip * 0.8, 0.0, 1.0);
		bevel = 1.0 - smoothstep(0.0, 0.03, ed);
		col = mix(tone, trim_color * (0.82 + 0.25 * n_hi), mortar);
		rough = mix(0.82, 0.95, mortar);
		grain = r2;
	}

	// weathering: rising damp near the pavement, rain streaks from the top, blotchy soot
	float damp = smoothstep(0.85, 0.0, uv.y);
	float streak = noise2(vec2(uv.x * 7.0, uv.y * 0.55) + seed) * smoothstep(3.4, 1.9, uv.y);
	col = mix(col, grime_color, clamp(damp * 0.28 + streak * 0.16 + smoothstep(0.55, 0.9, n_lo) * 0.1, 0.0, 0.55));
	col *= 0.9 + 0.2 * n_lo;
	col *= mix(0.9, 1.04, bevel * (1.0 - mortar));
	col = mix(col, col * 0.7, mortar * 0.5);

	// rain: wet masonry darkens, turns glossier and shows run-off streaks
	float wet_f = clamp((wetness - 0.12) / 0.88, 0.0, 1.0);
	col *= 1.0 - 0.28 * wet_f;
	rough = mix(rough, 0.18 + 0.25 * grain, wet_f * 0.85);

	ALBEDO = col;
	ROUGHNESS = mix(rough, min(rough, 0.3), gloss);
	SPECULAR = 0.35;
	METALLIC = 0.0;
}
