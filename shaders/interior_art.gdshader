shader_type spatial;
render_mode cull_back;
// Procedural framed art / posters for the shop walls. UV 0..1 on a QuadMesh (y up after flip).
uniform int style = 0;
uniform vec3 paper : source_color = vec3(0.93, 0.88, 0.76);
uniform vec3 c1 : source_color = vec3(0.72, 0.25, 0.16);
uniform vec3 c2 : source_color = vec3(0.16, 0.4, 0.48);
uniform vec3 c3 : source_color = vec3(0.95, 0.72, 0.3);
uniform vec3 c4 : source_color = vec3(0.9, 0.84, 0.7);
uniform float seed = 0.0;

float hash2(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float disc(vec2 p, vec2 c, float r) {
	float w = fwidth(length(p - c)) + 1e-4;
	return 1.0 - smoothstep(r - w, r + w, length(p - c));
}

float ring(vec2 p, vec2 c, float r, float th) {
	float w = fwidth(length(p - c)) + 1e-4;
	return 1.0 - smoothstep(th - w, th + w, abs(length(p - c) - r));
}

float rect(vec2 p, vec2 c, vec2 h) {
	vec2 d = abs(p - c) - h;
	vec2 w = fwidth(p) + 1e-4;
	float fx = 1.0 - smoothstep(-w.x, w.x, d.x);
	float fy = 1.0 - smoothstep(-w.y, w.y, d.y);
	return fx * fy;
}

float seg(vec2 p, vec2 a, vec2 b, float th) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
	float w = fwidth(p.x) * 1.5 + 1e-4;
	return 1.0 - smoothstep(th - w, th + w, length(pa - ba * h));
}

// rotated ellipse leaf
float leaf(vec2 p, vec2 c, vec2 r, float a) {
	vec2 d = p - c;
	float cs = cos(a);
	float sn = sin(a);
	vec2 q = vec2(d.x * cs + d.y * sn, -d.x * sn + d.y * cs) / r;
	float w = fwidth(q.x) + fwidth(q.y) + 1e-4;
	return 1.0 - smoothstep(1.0 - w, 1.0 + w, length(q));
}

void fragment() {
	vec2 uv = vec2(UV.x, 1.0 - UV.y);
	float m = 0.06;
	float inside = rect(uv, vec2(0.5), vec2(0.44, 0.44));
	vec3 col = paper * (0.93 + 0.1 * hash2(floor(UV * 500.0)));
	vec3 far = vec3(0.255, 0.22, 0.17);
	if (style == 0) {
		// sunset over the bay with a suspension bridge silhouette
		vec3 sky = mix(c2, c1, smoothstep(0.85, 0.35, uv.y));
		sky = mix(sky, c3, smoothstep(0.62, 0.45, uv.y) * 0.75);
		col = sky;
		col = mix(col, c3 * 1.15, disc(uv, vec2(0.56, 0.52), 0.17));
		col = mix(col, c3 * 1.25, ring(uv, vec2(0.56, 0.52), 0.24, 0.012) * 0.6);
		float water = smoothstep(0.41, 0.4, uv.y);
		vec3 sea = mix(c2 * 0.7, c2 * 1.05, smoothstep(0.38, 0.0, uv.y));
		float glint = (1.0 - smoothstep(0.0, 0.025, abs(fract(uv.x * 36.0) - 0.5))) * smoothstep(0.24, 0.0, abs(uv.x - 0.56)) * smoothstep(0.4, 0.1, uv.y);
		sea = mix(sea, c3, glint * 0.7);
		col = mix(col, sea, water);
		// hills + bridge
		float hill = smoothstep(0.46, 0.33 + 0.06 * sin(uv.x * 7.0 + seed), uv.y) * smoothstep(0.4, 0.42, uv.y);
		col = mix(col, c2 * 0.45, hill);
		float deck = seg(uv, vec2(0.0, 0.415), vec2(1.0, 0.415), 0.008);
		float tw = seg(uv, vec2(0.29, 0.4), vec2(0.29, 0.64), 0.008) + seg(uv, vec2(0.69, 0.4), vec2(0.69, 0.64), 0.008);
		float cables = (1.0 - smoothstep(0.004, 0.009, abs(uv.y - (0.64 - 0.25 * sin(clamp((uv.x - 0.29) / 0.4, 0.0, 1.0) * PI) * 0.75 - 0.0)))) * step(0.2, uv.x) * step(uv.x, 0.8) * step(0.4, uv.y);
		col = mix(col, c1 * 0.22, clamp(deck + tw + cables * 0.9, 0.0, 1.0) * 0.9);
	} else if (style == 1) {
		// bauhaus geometry
		col = paper;
		col = mix(col, c1, disc(uv, vec2(0.36, 0.55), 0.2));
		col = mix(col, c2, rect(uv, vec2(0.68, 0.42), vec2(0.16, 0.26)));
		col = mix(col, c3, ring(uv, vec2(0.62, 0.68), 0.14, 0.035));
		col = mix(col, c4, disc(uv, vec2(0.25, 0.26), 0.09));
		float bars = step(0.5, fract(uv.y * 26.0)) * rect(uv, vec2(0.5, 0.11), vec2(0.36, 0.025));
		col = mix(col, c1 * 0.7, bars * 0.8);
	} else if (style == 2) {
		// botanical sprig on cream paper
		col = paper * 0.97;
		float stem = seg(uv, vec2(0.44, 0.1), vec2(0.58, 0.48), 0.008) + seg(uv, vec2(0.58, 0.48), vec2(0.48, 0.86), 0.007);
		col = mix(col, c2 * 0.6, clamp(stem, 0.0, 1.0));
		for (int i = 0; i < 5; i++) {
			float fi = float(i);
			float y = 0.2 + fi * 0.145;
			float x = 0.455 + fi * 0.026 + 0.015 * fi * fi - 0.02 * fi;
			float side = mod(fi, 2.0) < 0.5 ? -1.0 : 1.0;
			col = mix(col, mix(c2, c1, 0.25 + 0.1 * fi), leaf(uv, vec2(x + side * 0.1, y + 0.03), vec2(0.075, 0.028), side * 0.55 + 0.2));
		}
		col = mix(col, c1, disc(uv, vec2(0.48, 0.86), 0.05));
		col = mix(col, c3, disc(uv, vec2(0.48, 0.86), 0.022));
	} else if (style == 3) {
		// retro wavy bands
		col = paper;
		float yy = uv.y + 0.045 * sin(uv.x * 9.0 + seed);
		float band = floor(yy * 7.0);
		float f = fract(yy * 7.0);
		float edge = smoothstep(0.0, 0.04, f) * smoothstep(1.0, 0.96, f);
		vec3 bc = mod(band, 4.0) < 0.5 ? c1 : (mod(band, 4.0) < 1.5 ? c3 : (mod(band, 4.0) < 2.5 ? c2 : c4));
		col = mix(paper, bc, edge * step(0.08, uv.y) * step(uv.y, 0.92) * step(0.08, uv.x) * step(uv.x, 0.92));
		col = mix(col, paper, disc(uv, vec2(0.5, 0.52), 0.13) * 0.9);
		col = mix(col, c1, ring(uv, vec2(0.5, 0.52), 0.13, 0.012));
	} else if (style == 4) {
		// cafe still life: cup, saucer and steam
		col = mix(c4, paper, smoothstep(0.5, 0.1, uv.y));
		col = mix(col, c3, disc(uv, vec2(0.5, 0.6), 0.27) * 0.85);
		col = mix(col, c2 * 0.55, rect(uv, vec2(0.5, 0.135), vec2(0.42, 0.045)));
		col = mix(col, paper, disc(uv, vec2(0.5, 0.215), 0.205) * 0.45);
		col = mix(col, c1, rect(uv, vec2(0.49, 0.27), vec2(0.13, 0.075)) * 0.0 + disc(uv, vec2(0.49, 0.29), 0.125) * 0.0);
		float cup = rect(uv, vec2(0.49, 0.29), vec2(0.12, 0.085)) * step(0.2, uv.y);
		cup = max(cup, disc(uv, vec2(0.49, 0.2), 0.12) * step(uv.y, 0.2)) + disc(uv, vec2(0.49, 0.33), 0.12) * 0.0;
		col = mix(col, c1, clamp(cup, 0.0, 1.0));
		col = mix(col, c3, rect(uv, vec2(0.49, 0.39), vec2(0.115, 0.018)));
		col = mix(col, c1, ring(uv, vec2(0.63, 0.3), 0.055, 0.02));
		for (int i = 0; i < 3; i++) {
			float fi = float(i);
			float sx = 0.44 + fi * 0.05;
			float wave = 0.018 * sin(uv.y * 34.0 + fi * 2.1);
			float st = (1.0 - smoothstep(0.007, 0.012, abs(uv.x - sx - wave))) * smoothstep(0.46 + fi * 0.02, 0.54, uv.y) * smoothstep(0.86, 0.66, uv.y);
			col = mix(col, paper * 0.96, st * 0.75);
		}
	} else {
		// geometric mountains under a sun
		col = mix(c2, c4, smoothstep(0.25, 0.95, uv.y));
		col = mix(col, c3, disc(uv, vec2(0.68, 0.68), 0.14));
		float zig = 0.34 + 0.12 * abs(fract(uv.x * 2.3 + 0.2) - 0.5) * 2.0;
		float m1 = smoothstep(zig + 0.01, zig - 0.01, uv.y);
		col = mix(col, c2 * 0.55, m1);
		float zig2 = 0.22 + 0.1 * abs(fract(uv.x * 3.1 + 0.55) - 0.5) * 2.0;
		float m2 = smoothstep(zig2 + 0.01, zig2 - 0.01, uv.y);
		col = mix(col, c1 * 0.6, m2);
		float snow = smoothstep(0.46, 0.5, uv.y) * m1 * step(fract(uv.x * 2.3 + 0.5), 0.35);
		col = mix(col, paper, snow * 0.7);
	}
	// mat + border so the print sits inside its frame
	col = mix(paper * 0.82, col, inside);
	col *= 1.0 - 0.18 * (1.0 - inside) * (1.0 - smoothstep(m * 0.4, m * 1.3, min(min(uv.x, 1.0 - uv.x), min(uv.y, 1.0 - uv.y))));
	col *= 0.94 + 0.1 * smoothstep(0.0, 0.2, min(min(uv.x, 1.0 - uv.x), min(uv.y, 1.0 - uv.y)));
	ALBEDO = col;
	ROUGHNESS = 0.72;
	SPECULAR = 0.3;
	EMISSION = col * 0.04;
}
