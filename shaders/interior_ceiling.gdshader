shader_type spatial;
render_mode cull_back;
// Suspended ceiling: acoustic / pressed-tin tiles on a grid with subtle stains and per-tile tone.
uniform vec3 color_a : source_color = vec3(0.82, 0.8, 0.75);
uniform vec3 color_b : source_color = vec3(0.52, 0.5, 0.44);   // T-bar grid metal
uniform vec3 stain_color : source_color = vec3(0.62, 0.52, 0.34);
uniform int pattern = 0;        // 0 plain acoustic, 1 pressed-tin squares, 2 timber battens
uniform vec2 panel = vec2(1.15, 0.58);
uniform float seed = 0.0;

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
}

void fragment() {
	vec2 p = lpos.xz + vec2(seed * 0.37, seed * 0.89);
	vec2 px = max(fwidth(p), vec2(0.001));
	vec2 c = p / panel;
	vec2 id = floor(c);
	vec2 f = fract(c);
	// distance to the tile seam in metres
	vec2 dm = min(f, 1.0 - f) * panel;
	float seam = 1.0 - smoothstep(0.004, 0.012 + px.x, min(dm.x, dm.y));
	float h = hash2(id + seed * 7.0);
	vec3 tile = color_a * (0.9 + 0.14 * h);
	float n = noise2(p * 3.5 + seed) * 0.6 + noise2(p * 24.0 + seed) * 0.4;
	if (pattern == 0) {
		// acoustic pin-holes and a faint water stain on some tiles
		float pin = step(0.72, hash2(floor(p * 55.0)));
		tile *= 0.95 + 0.09 * n;
		tile *= 1.0 - 0.13 * pin * smoothstep(0.4, 0.9, noise2(p * 5.0));
	} else if (pattern == 1) {
		// pressed tin: embossed diamond / ring motif inside each panel
		vec2 q = (f - 0.5) * 2.0;
		float d = max(abs(q.x), abs(q.y));
		float emboss = smoothstep(0.06, 0.0, abs(d - 0.72)) + (1.0 - smoothstep(0.18, 0.26, length(q)));
		float ridges = 1.0 - smoothstep(0.0, 0.08, abs(q.x + q.y) * 0.7);
		tile *= 0.94 + 0.12 * n;
		tile = mix(tile, tile * 1.18, clamp(emboss, 0.0, 1.0) * 0.55);
		tile *= 1.0 - 0.14 * (1.0 - ridges) * smoothstep(0.2, 0.8, d);
	} else {
		// timber battens: narrow boards across the panels
		float bs = fract(p.y / 0.11);
		float bseam = 1.0 - smoothstep(0.0, 0.05, min(bs, 1.0 - bs));
		tile *= (0.86 + 0.22 * h) * (1.0 - 0.35 * bseam);
		tile = mix(tile, color_b, 0.0);
		// hide the big panel seams in favour of beading
		seam = max(seam * 0.6, bseam * 0.25);
	}
	float stain = smoothstep(0.66, 0.95, noise2(p * 0.8 + seed * 2.0)) * noise2(p * 2.3 + 4.0);
	tile = mix(tile, tile * stain_color * 1.3, stain * 0.5);
	vec3 col = mix(tile, color_b * (0.85 + 0.3 * n), seam);
	// occlude the ceiling toward the wall edges so the room feels enclosed
	float wall_d = min(4.5 - abs(lpos.x), 3.5 - abs(lpos.z));
	col *= mix(0.66, 1.0, smoothstep(0.0, 0.7, wall_d));
	ALBEDO = col;
	ROUGHNESS = mix(0.82, 0.45, seam);
	METALLIC = seam * 0.55;
	SPECULAR = 0.35;
}
