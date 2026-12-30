shader_type spatial;
render_mode cull_back;
// Interior shop walls: patterned wallpaper / painted plaster above a chair rail and pie-crust
// panelled wainscot below. Local vertex position gives metre-scale coordinates on any wall box.
// pattern: 0 striped sprig, 1 diamond trellis, 2 medallion dots, 3 painted beadboard, 4 plain plaster.
uniform vec3 paper_color : source_color = vec3(0.80, 0.72, 0.58);
uniform vec3 ink_color : source_color = vec3(0.62, 0.50, 0.36);
uniform vec3 wainscot_color : source_color = vec3(0.34, 0.21, 0.13);
uniform vec3 wainscot_ink : source_color = vec3(0.2, 0.12, 0.08);
uniform vec3 lamp_tint : source_color = vec3(1.0, 0.86, 0.62);
uniform int pattern = 0;
uniform float rail_y = -0.57;
uniform float seed = 0.0;
uniform float blend_floor = 0.0;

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
	float wy = rail_y;
	vec2 uv;
	if (an.x > 0.5) {
		uv = vec2(lpos.z, lpos.y);
	} else if (an.z > 0.5) {
		uv = vec2(lpos.x, lpos.y);
	} else {
		uv = vec2(lpos.x, lpos.z);
	}
	vec2 px = max(fwidth(uv), vec2(0.0012));
	float n_lo = noise2(uv * 1.7 + seed);
	float n_hi = noise2(uv * 17.0 + seed * 3.0);
	vec3 col;
	float rough;
	float spec;
	if (uv.y > wy) {
		// ---- wallpaper ----
		float y = uv.y - wy;
		vec3 paper = paper_color * (0.9 + 0.14 * n_lo) * (0.95 + 0.09 * n_hi);
		// soft vertical wallpaper drops (slight seam bands) keep big walls from looking flat
		float drop = fract((uv.x + 0.31) / 0.53);
		paper *= 0.94 + 0.06 * smoothstep(0.0, 0.02, drop) * smoothstep(0.06, 0.02, drop) + 0.05 * (hash2(vec2(floor((uv.x + 0.31) / 0.53), seed)) - 0.5);
		float ink = 0.0;
		if (pattern == 0) {
			// french stripe: wide band + pin lines, with little sprigs between
			float bx = fract(uv.x / 0.36);
			float wide = 1.0 - smoothstep(0.16, 0.17, abs(bx - 0.5));
			float pin = (1.0 - smoothstep(0.012, 0.017, abs(bx - 0.5))) * (1.0 - smoothstep(0.22, 0.24, abs(bx - 0.5)));
			float sprig = 0.0;
			float sx = fract(uv.x / 0.18) - 0.5;
			float sy = fract(y / 0.22 + 0.25 * step(0.5, fract(uv.x / 0.36))) - 0.5;
			float diamond = (1.0 - smoothstep(0.075, 0.09, abs(sx) + abs(sy))) * (1.0 - smoothstep(0.028, 0.04, abs(sx) + abs(sy)));
			sprig = diamond * (1.0 - wide) * (1.0 - pin);
			ink = max(max(wide * 0.5, pin), sprig) * 0.0 + wide * 0.38 + pin * 0.75 + sprig * 0.9;
		} else if (pattern == 1) {
			// diamond trellis with dots in the openings
			vec2 d = vec2(uv.x, y) / 0.30;
			float tl = max(1.0 - smoothstep(0.035, 0.06, abs(fract(d.x + d.y) - 0.5)), 1.0 - smoothstep(0.035, 0.06, abs(fract(d.x - d.y) - 0.5)));
			vec2 c = fract(vec2(d.x + d.y, d.x - d.y) + 0.5) - 0.5;
			float dot_ = 1.0 - smoothstep(0.12, 0.17, length(c));
			ink = tl * 0.62 + dot_ * 0.8 * (1.0 - tl);
		} else if (pattern == 2) {
			// medallion ogee-ish dots: staggered small rosettes
			vec2 cell = vec2(uv.x / 0.26, y / 0.26);
			cell.x += 0.5 * mod(floor(cell.y), 2.0);
			vec2 c = fract(cell) - 0.5;
			float r = length(c);
			float a = atan(c.y, c.x);
			float petal = 0.2 + 0.07 * cos(a * 4.0);
			float ring = 1.0 - smoothstep(0.02, 0.045, abs(r - petal));
			float core = 1.0 - smoothstep(0.05, 0.075, r);
			ink = max(ring * 0.85, core);
		} else if (pattern == 3) {
			// painted beadboard / tongue-and-groove panelling with subtle grain
			float bx = fract(uv.x / 0.14);
			float gap = 1.0 - smoothstep(0.0, 0.07, min(bx, 1.0 - bx));
			float bead = 1.0 - smoothstep(0.03, 0.11, abs(bx - 0.5));
			float grain = noise2(vec2(uv.x * 60.0, y * 2.2) + seed);
			paper = paper_color * (0.86 + 0.16 * n_lo) * (0.93 + 0.14 * grain);
			paper *= 1.0 - 0.38 * gap + 0.1 * bead;
			ink = 0.0;
		} else {
			// plain plaster: trowel sweeps and a few hairline cracks
			float trowel = n_lo * 0.6 + noise2(uv * 5.1 + seed * 2.0) * 0.4;
			paper = mix(paper_color, paper_color * 1.12 + ink_color * 0.12, smoothstep(0.35, 0.75, trowel));
			paper *= 0.93 + 0.12 * n_hi;
			float crack = smoothstep(0.025, 0.0, abs(noise2(uv * 3.3 + seed) - 0.5)) * smoothstep(0.55, 0.85, noise2(uv * 1.1 + 5.0));
			paper *= 1.0 - 0.35 * crack;
			ink = 0.0;
		}
		col = mix(paper, ink_color * (0.92 + 0.16 * n_hi), clamp(ink, 0.0, 1.0) * 0.8);
		// gentle shading: darker toward the ceiling and in corners, a touch of age staining
		float ceil_shade = smoothstep(wy + 1.1, wy + 2.15, uv.y);
		col *= 1.0 - 0.16 * ceil_shade;
		col = mix(col, col * vec3(0.9, 0.85, 0.74), smoothstep(0.62, 0.95, n_lo) * 0.5);
		rough = mix(0.86, 0.68, n_hi * 0.5 + float(pattern == 3) * 0.5);
		spec = 0.28;
	} else {
		// ---- wainscot: painted panelled wood ----
		float wood = noise2(vec2(uv.x * 34.0, uv.y * 3.5) + seed);
		float blot = noise2(uv * 5.0 + seed * 1.7);
		vec3 paint = wainscot_color * (0.84 + 0.2 * wood * 0.5 + 0.2 * blot);
		// recessed panel bays along the wall
		float bay = 1.08;
		float cx = fract((uv.x + 0.54) / bay) - 0.5;
		float cy = (uv.y - (wy - 0.08)) / (wy - 0.08);
		float inset = 0.085;
		vec2 halfp = vec2(0.5 - inset / bay, 0.5 - 0.105);
		vec2 pc = vec2(cx, cy - 0.5);
		float in_x = 1.0 - smoothstep(halfp.x - px.x / bay * 1.5, halfp.x + px.x / bay * 1.5, abs(pc.x));
		float in_y = 1.0 - smoothstep(halfp.y - px.y * 1.5, halfp.y + px.y * 1.5, abs(pc.y));
		float inside = in_x * in_y;
		// bevel: highlight on the upper/left inside edge, shadow on lower/right
		float edge_y_top = smoothstep(0.34, 0.46, cy) * inside * (1.0 - smoothstep(0.0, 0.07, abs(pc.y - halfp.y + 0.02)));
		float edge_y_bot = smoothstep(0.54, 0.44, cy) * inside * (1.0 - smoothstep(0.0, 0.07, abs(pc.y + halfp.y + 0.02)));
		float edge_left = 1.0 - smoothstep(0.0, 0.05, abs(pc.x - halfp.x + 0.015));
		float edge_right = 1.0 - smoothstep(0.0, 0.05, abs(pc.x + halfp.x + 0.015));
		float bevel_hi = clamp((edge_left + edge_y_top) * inside, 0.0, 1.0);
		float bevel_lo = clamp((edge_right + edge_y_bot) * inside, 0.0, 1.0);
		float groove = 1.0 - smoothstep(0.0, 0.022, abs(abs(pc.x) - halfp.x) * in_y + abs(abs(pc.y) - halfp.y) * in_x);
		// raised field: inner routed border
		float field = inside;
		float field_inset_x = 1.0 - smoothstep(halfp.x - 0.075, halfp.x - 0.06, abs(pc.x));
		float field_inset_y = 1.0 - smoothstep(halfp.y - 0.075, halfp.y - 0.06, abs(pc.y));
		float inner = field_inset_x * field_inset_y;
		paint = mix(paint, paint * 1.13 + wainscot_ink * 0.18, inside * 0.45);
		paint *= 1.0 + 0.2 * bevel_hi - 0.3 * bevel_lo;
		paint *= 1.0 - 0.38 * groove;
		paint *= 1.0 - 0.1 * (1.0 - inner) * inside;
		// darker toward the floor where shoes and mops scuff it
		paint *= mix(0.62, 1.0, smoothstep(-0.72, -0.3, uv.y));
		paint *= 0.92 + 0.14 * n_lo;
		col = mix(paint, wainscot_ink * 0.7, groove * 0.35);
		rough = mix(0.42, 0.3, inside) + 0.14 * wood;
		spec = 0.55;
	}
	// soft darkening where wall meets floor/ceiling to seat the geometry
	col *= mix(0.74, 1.0, smoothstep(-1.55, -1.2, uv.y));
	col *= mix(1.0, 0.9, smoothstep(1.2, 1.55, uv.y));
	ALBEDO = col;
	ROUGHNESS = clamp(rough, 0.08, 1.0);
	SPECULAR = spec;
	METALLIC = 0.0;
}
