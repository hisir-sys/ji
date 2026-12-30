shader_type spatial;
render_mode cull_back;
// Stained & lacquered wood (or painted plank joinery) for counters, shelves, fascia boards and
// doors. Metre-scale coordinates derived from model-space position and normal.
uniform vec3 color_a : source_color = vec3(0.42, 0.25, 0.14);
uniform vec3 color_b : source_color = vec3(0.2, 0.1, 0.05);
uniform float paint = 0.0;            // 0 = varnished timber, 1 = painted joinery
uniform int planks = 0;               // 0 none, 1 boards along y (vertical seams), 2 boards along y (horizontal seams)
uniform float plank_w = 0.16;
uniform float gloss = 0.5;
uniform float seed = 0.0;
uniform float grain_axis = 0.0;       // 0 grain runs along uv.x, 1 grain runs along uv.y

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
		uv = vec2(lpos.z, lpos.y);
	} else if (an.y > 0.5) {
		uv = vec2(lpos.x, lpos.z);
	} else {
		uv = vec2(lpos.x, lpos.y);
	}
	uv += vec2(seed * 0.93, seed * 0.47);
	vec2 px = max(fwidth(uv), vec2(0.0015));
	vec2 g = grain_axis > 0.5 ? uv.yx : uv;
	float seam = 0.0;
	float plank_tone = 0.5;
	if (planks == 1) {
		float ci = floor(uv.x / plank_w);
		plank_tone = hash2(vec2(ci, seed + 2.0));
		float fx = fract(uv.x / plank_w);
		seam = 1.0 - smoothstep(0.0, 0.03 + px.x / plank_w * 1.5, min(fx, 1.0 - fx));
		uv += vec2(plank_tone * 3.3, 0.0);
	} else if (planks == 2) {
		float ci = floor(uv.y / plank_w);
		plank_tone = hash2(vec2(ci, seed + 5.0));
		float fy = fract(uv.y / plank_w);
		seam = 1.0 - smoothstep(0.0, 0.035 + px.y / plank_w * 1.5, min(fy, 1.0 - fy));
		uv += vec2(plank_tone * 2.7, 0.0);
	}
	float warp = noise2(g * vec2(1.3, 4.5) + seed);
	// cathedral grain: warped long streaks plus fine pores
	float band = noise2(vec2(g.x * 3.4 + warp * 1.6, g.y * 26.0) + seed * 3.0);
	float fine = noise2(vec2(g.x * 12.0 + warp, g.y * 90.0) + seed);
	float ring = 0.5 + 0.5 * sin((g.y * 44.0 + warp * 7.0 + g.x * 1.5));
	vec3 wood = mix(color_b, color_a, clamp(0.25 + 0.55 * band + 0.2 * ring, 0.0, 1.0));
	wood *= 0.86 + 0.22 * fine;
	wood *= 0.9 + 0.2 * plank_tone;
	vec3 col = mix(wood, color_a * (0.94 + 0.12 * band + 0.06 * ring), paint);
	col = mix(col, color_b * 0.55, seam * 0.85);
	float rough = mix(0.36, 0.62, band);
	rough = mix(rough, 0.55 + 0.25 * (paint - 0.5), paint * 0.7);
	rough = mix(rough, 0.8, seam);
	ALBEDO = col;
	ROUGHNESS = clamp(mix(rough, 0.16 + 0.22 * band, gloss * 0.85), 0.05, 1.0);
	SPECULAR = mix(0.4, 0.65, gloss);
	METALLIC = 0.0;
}
