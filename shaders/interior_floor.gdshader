shader_type spatial;
render_mode cull_back;
// Interior shop floor, metre-scale from local vertex position. Styles:
// 0 classic checker tiles, 1 wood planks, 2 terrazzo, 3 small ceramic tiles.
uniform int style = 0;
uniform vec3 color_a : source_color = vec3(0.85, 0.82, 0.74);
uniform vec3 color_b : source_color = vec3(0.1, 0.11, 0.13);
uniform vec3 color_c : source_color = vec3(0.55, 0.36, 0.2);
uniform vec3 grout_color : source_color = vec3(0.22, 0.2, 0.18);
uniform float tile_size = 0.58;
uniform float gloss = 0.85;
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
	vec2 p = lpos.xz + vec2(seed * 0.71, seed * 1.13);
	vec2 px = max(fwidth(p), vec2(0.001));
	vec3 col;
	float rough = 0.2;
	float grout = 0.0;
	float tile_id = 0.0;
	float joint = 0.006;

	if (style == 1) {
		// wood planks running along x with staggered butt joints
		float pw = tile_size * 0.28;
		float row = floor(p.y / pw);
		float fy = fract(p.y / pw);
		float off = hash2(vec2(row, 3.7 + seed)) * 1.4;
		float pl = tile_size * 2.1;
		float cx = floor((p.x + off) / pl);
		float fx = fract((p.x + off) / pl);
		float id = hash2(vec2(cx, row) + seed);
		vec3 wood = mix(color_c, color_b, 0.35 + 0.5 * id);
		float grain = noise2(vec2(p.x * 2.2 + id * 40.0, p.y * 46.0 + id * 9.0));
		float grain2 = noise2(vec2(p.x * 9.0, p.y * 110.0 + row * 13.0));
		float ring = 0.5 + 0.5 * sin((p.y + noise2(vec2(p.x * 1.4, p.y * 4.0 + id * 20.0)) * 0.22) * 150.0);
		wood *= 0.76 + 0.3 * grain + 0.12 * grain2 + 0.12 * (ring - 0.5);
		float seam_y = 1.0 - smoothstep(0.0, 0.035 + px.y / pw, min(fy, 1.0 - fy));
		float seam_x = 1.0 - smoothstep(0.0, 0.004 / pl + px.x / pl, min(fx, 1.0 - fx));
		grout = max(seam_y, seam_x * 0.9);
		wood = mix(wood, grout_color, grout * 0.8);
		col = wood;
		rough = mix(0.22 + 0.2 * grain, 0.7, grout);
		tile_id = id;
	} else if (style == 2) {
		// terrazzo: polished stone with aggregate chips inside big slabs
		vec2 slab = p / 1.15;
		vec2 sf = fract(slab);
		float seam = 1.0 - smoothstep(0.0, 0.006 / 1.15 + px.x / 1.15, min(min(sf.x, 1.0 - sf.x), min(sf.y, 1.0 - sf.y)));
		vec2 c1 = floor(p * 26.0);
		vec2 c2 = floor(p * 11.0 + 3.1);
		float h1 = hash2(c1 + seed * 7.0);
		float h2 = hash2(c2 + seed * 3.0);
		float d1 = length(fract(p * 26.0) - 0.5 - (vec2(hash2(c1 + 1.7), hash2(c1 + 5.1)) - 0.5) * 0.5);
		float d2 = length(fract(p * 11.0 + 3.1) - 0.5 - (vec2(hash2(c2 + 2.7), hash2(c2 + 4.1)) - 0.5) * 0.6);
		vec3 stone = color_a * (0.9 + 0.16 * noise2(p * 3.1 + seed));
		float chip1 = step(0.62, h1) * (1.0 - smoothstep(0.16, 0.26, d1));
		float chip2 = step(0.7, h2) * (1.0 - smoothstep(0.2, 0.34, d2));
		vec3 chip_col = mix(color_b, color_c, step(0.5, hash2(c1 + seed)));
		stone = mix(stone, chip_col, clamp(chip1 * 0.7 + chip2 * 0.55, 0.0, 1.0));
		float slab_var = hash2(floor(slab) + seed);
		stone *= 0.9 + 0.16 * slab_var;
		stone = mix(stone, grout_color, seam * 0.85);
		col = stone;
		rough = mix(0.1 + 0.08 * slab_var, 0.55, seam);
		grout = seam;
		tile_id = slab_var;
	} else {
		// square tiles (checker when tile_size is large, brick-bond mosaic when small)
		float s = tile_size;
		float row = floor(p.y / s);
		float off = style == 3 ? mod(row, 2.0) * 0.5 : 0.0;
		float cx = floor(p.x / s + off);
		float fx = fract(p.x / s + off);
		float fy = fract(p.y / s);
		float id = hash2(vec2(cx, row) + seed * 5.0);
		float even = mod(cx + row, 2.0);
		vec3 tone = mix(color_a, color_b, even);
		if (style == 3) {
			tone = mod(cx + row * 2.0, 3.0) < 0.5 ? color_c : tone;
			tone = mix(tone, color_a, 0.25 * hash2(vec2(row, cx) + 9.0));
		}
		tone *= 0.88 + 0.22 * id;
		// faint marbling inside the tile
		float marble = noise2(vec2(p.x * 5.0 + id * 11.0, p.y * 5.0)) * 0.6 + noise2(p * 17.0 + id * 7.0) * 0.4;
		tone *= 0.93 + 0.13 * marble;
		vec2 e = vec2(fx * s, fy * s);
		vec2 e2 = vec2((1.0 - fx) * s, (1.0 - fy) * s);
		float ed = min(min(e.x, e2.x), min(e.y, e2.y));
		float gw = style == 3 ? joint * 0.55 : joint;
		grout = 1.0 - smoothstep(gw * 0.5, gw * 0.5 + 0.003 + px.x, ed);
		float bevel = 1.0 - smoothstep(0.0, gw * 3.0, ed);
		tone *= 1.0 - 0.1 * bevel;
		col = mix(tone, grout_color * (0.8 + 0.3 * marble), grout);
		rough = mix(0.1 + 0.12 * id + 0.08 * marble, 0.78, grout);
		tile_id = id;
	}

	// wear: a lighter scuffed path through the middle of the shop and soft grime by the walls
	float path = exp(-pow((p.x - 0.2) / 1.7, 2.0)) * (0.55 + 0.45 * noise2(p * 1.3 + seed));
	float scuff = noise2(p * 7.0 + seed * 2.0);
	col *= 1.0 - 0.1 * path * (0.5 + 0.5 * scuff);
	rough += 0.12 * path * scuff;
	// darkened corners near the walls (approximate ambient occlusion)
	float wall_d = min(4.5 - abs(p.x), 3.5 - abs(p.y));
	col *= mix(0.62, 1.0, smoothstep(0.0, 0.85, wall_d));
	if (style != 2) {
		rough = mix(rough, 0.9, (1.0 - smoothstep(0.0, 0.5, wall_d)) * 0.45);
	}
	ALBEDO = col;
	ROUGHNESS = clamp(mix(rough, 0.62, (1.0 - gloss)) + 0.04 * (tile_id - 0.5), 0.04, 1.0);
	SPECULAR = mix(0.5, 0.72, gloss) * (1.0 - grout * 0.7);
	METALLIC = 0.0;
}
