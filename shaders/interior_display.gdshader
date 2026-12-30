shader_type spatial;
render_mode cull_back;
// Lit shop window backdrop: a tiny painted diorama seen through the glass. Shelves of goods,
// books, cafe counter or hanging wares are drawn per pixel and glow warmly, especially at night.
// mode: 0 grocery shelves, 1 bookshop, 2 cafe counter, 3 hanging wares, 4 produce crates.
uniform int mode = 0;
uniform vec3 wall_a : source_color = vec3(0.96, 0.78, 0.52);
uniform vec3 wall_b : source_color = vec3(0.36, 0.22, 0.13);
uniform vec3 accent : source_color = vec3(0.72, 0.25, 0.16);
uniform vec3 curtain : source_color = vec3(0.86, 0.8, 0.68);
uniform vec3 p1 : source_color = vec3(0.8, 0.2, 0.16);
uniform vec3 p2 : source_color = vec3(0.2, 0.5, 0.6);
uniform vec3 p3 : source_color = vec3(0.95, 0.75, 0.3);
uniform vec3 p4 : source_color = vec3(0.3, 0.55, 0.28);
uniform float seed = 0.0;
uniform float brightness = 1.0;

global uniform float night_amount;

float hash2(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float line(float x, float at, float hw) {
	return 1.0 - smoothstep(hw * 0.6, hw, abs(x - at));
}

float boxm(vec2 p, vec2 lo, vec2 hi) {
	return step(lo.x, p.x) * step(p.x, hi.x) * step(lo.y, p.y) * step(p.y, hi.y);
}

void fragment() {
	vec2 uv = vec2(UV.x, 1.0 - UV.y);
	vec2 px = max(fwidth(uv), vec2(0.0012));
	// warm graded back wall lit from two ceiling lamps
	float lamp = exp(-pow((uv.x - 0.33) * 2.4, 2.0) - pow((uv.y - 0.93) * 3.2, 2.0)) + exp(-pow((uv.x - 0.67) * 2.4, 2.0) - pow((uv.y - 0.93) * 3.2, 2.0));
	vec3 col = mix(wall_b, wall_a, smoothstep(0.05, 0.9, uv.y) * 0.75 + 0.25 * lamp);
	col *= 0.72 + 0.6 * lamp;
	col *= 0.9 + 0.2 * hash2(floor(uv * 240.0) + seed);

	// floor / counter base
	float floor_y = 0.13;
	vec3 floor_col = mix(wall_b * 0.5, wall_b * 0.95, smoothstep(0.0, floor_y, uv.y));
	col = mix(col, floor_col, smoothstep(floor_y + 0.004, floor_y - 0.004, uv.y));
	col = mix(col, wall_a * 0.5, line(uv.y, floor_y, 0.006) * 0.6);

	// ---- displays ----
	if (mode == 0 || mode == 1) {
		for (int s = 0; s < 3; s++) {
			float sy = 0.2 + float(s) * 0.245;
			col = mix(col, wall_b * 0.55, smoothstep(sy + 0.004, sy - 0.004, uv.y) * step(sy - 0.05, uv.y));
			col = mix(col, wall_a * 0.75, line(uv.y, sy, 0.012) * 0.75);
			float cx = (uv.x - 0.1) / 0.1;
			float ci = floor(cx);
			float fx = fract(cx);
			float h = hash2(vec2(ci, float(s) * 3.0 + seed));
			float inx = step(0.1, uv.x) * step(uv.x, 0.9);
			if (mode == 0) {
				float w = 0.55 + 0.3 * hash2(vec2(ci, 2.0 + float(s)));
				float hgt = 0.34 + 0.22 * h;
				float item = boxm(vec2(fx, uv.y - sy), vec2(0.5 - w * 0.4, 0.0), vec2(0.5 + w * 0.4, hgt));
				// bottle neck on some
				float bottle = step(0.62, h) * boxm(vec2(fx, uv.y - sy), vec2(0.42, hgt), vec2(0.58, hgt + 0.1));
				float col_pick = hash2(vec2(ci * 3.0 + 1.0, float(s) + seed));
				vec3 pc = col_pick < 0.25 ? p1 : (col_pick < 0.5 ? p2 : (col_pick < 0.75 ? p3 : p4));
				float label = step(0.38, hgt * 0.6) * boxm(vec2(fx, uv.y - sy), vec2(0.55, hgt * 0.35), vec2(0.95, hgt * 0.55));
				pc = mix(pc, vec3(0.95, 0.9, 0.8), label * 0.65);
				col = mix(col, pc * (0.55 + 0.5 * smoothstep(0.15, 0.0, fx - 0.5)), clamp(item + bottle, 0.0, 1.0) * inx);
			} else {
				// leaning books
				float bh = 0.66 + 0.24 * h - 0.1 * fx;
				float cover = step(fx, 0.76) * step(fx, 0.1 + (uv.y - sy) / max(bh, 0.01) * 0.62);
				float col_pick = hash2(vec2(ci * 5.0 + 1.0, float(s) + seed));
				vec3 bc = col_pick < 0.25 ? p1 : (col_pick < 0.5 ? p2 : (col_pick < 0.75 ? p3 : p4));
				float stripes = line(fract(fx * 9.0), 0.5, 0.12) * 0.25;
				col = mix(col, bc * (0.7 + 0.4 * stripes), cover * inx * step(uv.y, sy + bh));
			}
		}
	} else if (mode == 2) {
		// cafe: chalk menu board, pastry dome and stacked cups on the counter
		vec3 board = vec3(0.07, 0.09, 0.08);
		float mb = boxm(uv, vec2(0.2, 0.52), vec2(0.8, 0.86));
		col = mix(col, board, mb);
		float chalk = 0.0;
		for (int r = 0; r < 5; r++) {
			float ly = 0.57 + float(r) * 0.058;
			float wv = 0.1 + 0.18 * hash2(vec2(float(r), seed));
			chalk += boxm(vec2(uv.x, uv.y), vec2(0.24, ly), vec2(0.24 + wv, ly + 0.02)) * step(0.2, uv.x - wv * 2.0);
			chalk += boxm(vec2(uv.x, uv.y), vec2(0.58 + hash2(vec2(float(r), 4.0)), ly), vec2(0.72, ly + 0.02));
		}
		col = mix(col, vec3(0.93, 0.9, 0.8), clamp(chalk, 0.0, 1.0) * mb * 0.9);
		// counter front
		col = mix(col, accent * 0.7, boxm(uv, vec2(0.0, 0.13), vec2(1.0, 0.24)));
		col = mix(col, wall_b * 0.45, line(uv.y, 0.245, 0.008));
		// cake dome
		float dc = length((uv - vec2(0.34, 0.24)) * vec2(1.0, 0.85));
		float dome = (1.0 - smoothstep(0.115, 0.125, dc)) * step(0.24, uv.y);
		col = mix(col, mix(vec3(0.95, 0.9, 0.8), p3, 0.35), dome * 0.75);
		col = mix(col, p1 * 0.85, (1.0 - smoothstep(0.05, 0.06, length((uv - vec2(0.34, 0.275)) * vec2(1.0, 0.8)))) * step(0.245, uv.y));
		col = mix(col, wall_a * 0.9, line(dc, 0.118, 0.01) * step(0.24, uv.y) * 0.6);
		// cup stack + register
		for (int s = 0; s < 3; s++) {
			float cy = 0.255 + float(s) * 0.055;
			col = mix(col, p4 * (0.8 + 0.15 * float(s)), boxm(uv, vec2(0.6, cy), vec2(0.67, cy + 0.05)));
			col = mix(col, wall_a, line(uv.x, 0.672, 0.004) * boxm(uv, vec2(0.6, cy), vec2(0.68, cy + 0.05)));
		}
		col = mix(col, wall_b * 0.5, boxm(uv, vec2(0.74, 0.24), vec2(0.9, 0.4)));
		col = mix(col, p2 * 1.2, boxm(uv, vec2(0.765, 0.31), vec2(0.875, 0.38)));
	} else if (mode == 3) {
		// hanging wares from a brass rail
		col = mix(col, wall_b * 0.5, line(uv.y, 0.82, 0.012));
		for (int i = 0; i < 7; i++) {
			float fi = float(i);
			float x = 0.16 + fi * 0.113 + 0.02 * (hash2(vec2(fi, seed)) - 0.5);
			float len = 0.2 + 0.25 * hash2(vec2(fi, 3.0 + seed));
			float top = 0.81 - len;
			float wd = 0.032 + 0.022 * hash2(vec2(fi, 7.0 + seed));
			float col_pick = hash2(vec2(fi * 3.0, 1.0 + seed));
			vec3 pc = col_pick < 0.25 ? p1 : (col_pick < 0.5 ? p2 : (col_pick < 0.75 ? p3 : p4));
			float body = boxm(uv, vec2(x - wd, top), vec2(x + wd, 0.81));
			float rounded = 1.0 - smoothstep(wd - 0.004, wd, length((uv - vec2(x, top)) * vec2(1.0, 1.25)));
			col = mix(col, pc * (0.75 + 0.35 * smoothstep(x - wd, x + wd, uv.x)), clamp(body + rounded, 0.0, 1.0));
			col = mix(col, wall_b * 0.4, line(uv.x, x, 0.004) * step(top, uv.y));
			col = mix(col, vec3(0.95, 0.9, 0.8), line(uv.y, top + 0.03, 0.008) * step(abs(uv.x - x), wd - 0.012) * 0.65);
		}
		// table with wrapped parcels below
		col = mix(col, accent * 0.65, boxm(uv, vec2(0.0, 0.13), vec2(1.0, 0.2)));
		for (int i = 0; i < 4; i++) {
			float fi = float(i);
			float x = 0.18 + fi * 0.21;
			float h = 0.12 + 0.1 * hash2(vec2(fi, 11.0 + seed));
			vec3 pc = mod(fi, 2.0) < 0.5 ? p3 : p2;
			col = mix(col, pc * 0.8, boxm(uv, vec2(x, 0.2), vec2(x + 0.14, 0.2 + h)));
			col = mix(col, wall_a * 0.8, line(uv.x, x + 0.07, 0.006) * boxm(uv, vec2(x, 0.2), vec2(x + 0.14, 0.2 + h)));
		}
	} else {
		// produce crates tilted toward the glass
		for (int r = 0; r < 3; r++) {
			float fy = 0.16 + float(r) * 0.2;
			col = mix(col, wall_b * 0.5, boxm(uv, vec2(0.12, fy), vec2(0.88, fy + 0.02)));
			col = mix(col, wall_a * 0.8, boxm(uv, vec2(0.12, fy - 0.1), vec2(0.88, fy + 0.02)) * step(0.78, fract(uv.x * 13.0)) * 0.55 + boxm(uv, vec2(0.12, fy), vec2(0.88, fy + 0.025)) * 0.75);
			float cx = (uv.x - 0.14) / 0.085;
			float ci = floor(cx);
			float fx = fract(cx);
			float col_pick = hash2(vec2(ci + float(r) * 17.0, seed));
			vec3 pc = col_pick < 0.25 ? p1 : (col_pick < 0.5 ? p2 : (col_pick < 0.75 ? p3 : p4));
			float rad = 0.5 + 0.08 * hash2(vec2(ci, 3.0 + float(r)));
			float pile = 1.0 - smoothstep(rad - 0.08, rad, length(vec2((fx - 0.5) * 0.85, uv.y - fy - 0.03 + (fx - 0.5) * (fx - 0.5) * 0.9)));
			float inx = step(0.14, uv.x) * step(uv.x, 0.86) * step(fy, uv.y);
			col = mix(col, pc * (0.65 + 0.5 * (1.0 - fx * 0.6)), pile * inx);
		}
	}

	// curtains at the sides with vertical folds and a scalloped inner hem
	float side = min(uv.x, 1.0 - uv.x);
	float hem = 0.085 + 0.03 * sin(uv.y * 26.0);
	float curtain_mask = 1.0 - smoothstep(hem - px.x, hem + px.x, side);
	vec3 cu = curtain * (0.62 + 0.42 * (0.5 + 0.5 * sin(side * 150.0 + seed))) * (0.82 + 0.22 * smoothstep(0.0, 0.9, uv.y));
	col = mix(col, cu, curtain_mask);
	// subtle glass dirt/vignette near the frame
	col *= 0.78 + 0.22 * smoothstep(0.0, 0.16, min(min(uv.x, 1.0 - uv.x), min(uv.y, 1.0 - uv.y)));

	float lit = 0.62 + 0.7 * clamp(night_amount, 0.0, 1.0);
	ALBEDO = col * 0.35;
	ROUGHNESS = 0.9;
	EMISSION = col * brightness * lit * (0.9 + 0.35 * lamp);
}
