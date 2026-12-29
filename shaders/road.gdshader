shader_type spatial;
render_mode cull_back;
// Streets. CUSTOM0 = (length, trim at start, trim at end, kind): 0 carriageway, 1 zebra crossing, 2 sidewalk, 3 kerb.
// UV = (metres across from the centre line, metres along), UV2 = (half width, lanes), COLOR.r = one way, COLOR.g = arterial.
uniform sampler2DArray ground_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray ground_normal : hint_normal, filter_linear_mipmap, repeat_enable;
// Baked ambient occlusion of the tile (65 x 65, 8 m spacing): streets close to tall walls get less sky.
uniform sampler2D ground_ao : hint_default_white, filter_linear, repeat_disable;
uniform float ao_strength = 0.85;
uniform vec2 tile_origin;

global uniform float wetness;

varying flat vec4 info;
varying vec3 wpos;

void vertex() {
	info = CUSTOM0;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash2(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1, 0)), f.x), mix(hash2(i + vec2(0, 1)), hash2(i + vec2(1, 1)), f.x), f.y);
}

// distance to the nearest edge of a jittered cell pattern, for cracks
float cell_edge(vec2 p) {
	vec2 i = floor(p);
	float first = 8.0;
	float second = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 c = i + vec2(float(x), float(y));
			float d = length(c + vec2(hash2(c), hash2(c + 17.3)) - p);
			if (d < first) { second = first; first = d; }
			else if (d < second) second = d;
		}
	}
	return second - first;
}

float line(float x, float at, float half_w, float w) {
	return clamp((half_w - abs(x - at)) / w + 0.5, 0.0, 1.0);
}

void fragment() {
	int kind = int(info.w + 0.5);
	float layer = kind == 2 ? 1.0 : (kind == 3 ? 1.0 : 0.0);
	float scale = kind == 0 || kind == 1 ? 5.0 : 2.5;
	vec3 col = texture(ground_color, vec3(wpos.xz / scale, layer)).rgb;
	float wear = texture(ground_color, vec3(wpos.xz / 31.0, 4.0)).g;
	col *= 0.8 + 0.8 * wear;
	float rough = 0.88;
	float spec_var = 1.0;
	float micro_r = 0.0;
	vec2 px = max(fwidth(UV), vec2(0.002));
	float x = UV.x;
	if (kind == 0) {
		col *= vec3(0.5, 0.51, 0.54);
		// repair patches, then cracks close to the eye
		vec2 patch_cell = floor(vec2(UV.x / 3.1, UV.y / 5.7));
		if (hash2(patch_cell + floor(wpos.xz / 97.0)) > 0.9) col *= 0.72;
		float near = 1.0 - smoothstep(18.0, 40.0, length(VERTEX));
		if (near > 0.0) {
			vec2 warp = vec2(noise2(wpos.xz * 2.3), noise2(wpos.xz * 2.3 + 9.0)) * 0.35;
			float crack = 1.0 - smoothstep(0.008, 0.03, cell_edge(wpos.xz / 1.7 + warp));
			col *= 1.0 - 0.45 * crack * near * smoothstep(0.45, 0.75, noise2(wpos.xz / 6.0));
			// close-up asphalt: aggregate grain and chips, plus the odd dark tar seam wandering across the lanes
			float agg = noise2(wpos.xz * 21.0 + 4.7);
			float chip = hash2(floor(wpos.xz * 58.0));
			col *= 1.0 + ((agg - 0.5) * 0.26 + (chip - 0.5) * 0.18) * near;
			micro_r = ((agg - 0.5) * 0.22 - (chip - 0.5) * 0.14) * near;
			spec_var = 1.0 + (chip - 0.5) * 0.3 * near;
			vec2 tq = wpos.xz + vec2(noise2(wpos.xz * 1.7), noise2(wpos.xz * 1.7 + 5.3)) * 0.45;
			vec2 tid = floor(tq / vec2(4.3, 3.7));
			vec2 tf = fract(tq / vec2(4.3, 3.7));
			float seam = max(step(0.72, hash2(tid + 3.1)) * (1.0 - smoothstep(0.0, 0.016, abs(tf.x - 0.5))),
					step(0.78, hash2(tid + 7.7)) * (1.0 - smoothstep(0.0, 0.016, abs(tf.y - 0.5))));
			col *= 1.0 - 0.36 * seam * near;
			rough = mix(rough, 0.4, seam * near * 0.7);
		}
		// damp, polished stretches that catch the sky
		rough = clamp(mix(0.82, 0.42, smoothstep(0.55, 0.85, noise2(wpos.xz / 11.0))) + micro_r, 0.24, 0.95);
		float hw = UV2.x;
		float lanes = UV2.y;
		float s = UV.y;
		bool clear = s > info.y + 3.0 && s < info.x - info.z - 3.0;
		// tyre tracks
		float lane_w = 2.0 * hw / max(lanes, 2.0);
		float in_lane = fract((x + hw) / lane_w);
		col *= 1.0 - 0.1 * (line(in_lane, 0.28, 0.09, 0.05) + line(in_lane, 0.72, 0.09, 0.05));
		if (clear && hw > 3.2) {
			float dash = step(fract(s / 9.0), 0.34);
			float paint_w = 0.0;
			float paint_y = 0.0;
			if (COLOR.r < 0.5) {
				if (COLOR.g > 0.5) paint_y = max(line(x, -0.16, 0.06, px.x), line(x, 0.16, 0.06, px.x));
				else if (hw > 4.2 && lanes > 1.5) paint_y = line(x, 0.0, 0.06, px.x) * step(fract(s / 9.0), 0.55);
				if (lanes >= 4.0) paint_w = (line(abs(x), lane_w, 0.06, px.x)) * dash;
			} else {
				for (float k = 1.0; k < min(lanes, 6.0); k += 1.0) paint_w = max(paint_w, line(x, -hw + k * 2.0 * hw / lanes, 0.06, px.x) * dash);
			}
			if (COLOR.g > 0.5) paint_w = max(paint_w, line(abs(x), hw - 0.35, 0.07, px.x));
			float fade = 0.75 + 0.25 * wear * 3.0;
			col = mix(col, vec3(0.62, 0.62, 0.58) * fade, paint_w * 0.85);
			col = mix(col, vec3(0.62, 0.42, 0.04) * fade, paint_y * 0.9);
		}
		// gutter grime
		col *= 1.0 - 0.18 * smoothstep(hw - 0.7, hw, abs(x));
		// manhole covers in some lanes
		float run = floor(s / 23.0);
		vec2 lid = vec2(x - (hash2(vec2(run, 3.0)) - 0.5) * hw * 1.2, s - (run + 0.3 + 0.4 * hash2(vec2(run, 5.0))) * 23.0);
		float d = length(lid);
		float cover = 1.0 - smoothstep(0.34, 0.34 + px.x, d);
		if (cover > 0.0 && clear) {
			float rings = 0.8 + 0.35 * step(0.5, fract(d * 14.0)) + 0.25 * step(0.5, fract((lid.x + lid.y) * 9.0));
			col = mix(col, vec3(0.045, 0.043, 0.04) * rings, cover);
			rough = mix(rough, 0.45, cover);
		}
	} else if (kind == 1) {
		col *= vec3(0.55, 0.56, 0.58);
		// continental crossing: bars run along the road
		float bar = line(fract(x / 1.2), 0.5, 0.27, px.x / 1.2);
		col = mix(col, vec3(0.66, 0.66, 0.62), bar * (0.7 + wear));
	} else if (kind == 2) {
		col *= vec3(0.68, 0.66, 0.62);
		// stains and chewing-gum spots
		col *= 0.82 + 0.3 * noise2(wpos.xz / 2.4);
		col *= 1.0 - 0.35 * step(0.985, hash2(floor(wpos.xz * 7.0)));
		float joint = max(line(fract(UV.y / 1.5), 0.0, 0.008, px.y / 1.5), line(fract(UV.x / 1.5), 0.0, 0.008, px.x / 1.5));
		col *= 1.0 - 0.35 * joint;
	} else {
		col *= 0.85;
		rough = 0.8;
	}
	// water: it lies in the gutters and hollows first, and everywhere after rain
	float gutter = kind == 0 ? smoothstep(UV2.x - 1.5, UV2.x - 0.25, abs(UV.x)) : 0.0;
	float hollow = noise2(wpos.xz / 4.3) * 0.66 + noise2(wpos.xz / 1.15) * 0.34 + gutter * 0.15 + wetness * 0.32;
	hollow -= kind == 2 ? 0.07 : 0.0;
	float damp = smoothstep(0.7, 0.82, hollow);
	float puddle = smoothstep(0.8, 0.83, hollow);
	col *= mix(1.0, 0.68, wetness);
	rough = mix(rough, 0.24, wetness * 0.8);
	col *= 1.0 - 0.3 * damp;
	rough = mix(rough, 0.3, damp);
	col = mix(col, col * 0.55, puddle);
	rough = mix(rough, 0.015, puddle);
	vec3 bumps = texture(ground_normal, vec3(wpos.xz / scale, layer)).rgb;
	vec3 flat_water = vec3(0.5, 0.5, 1.0);
	if (puddle > 0.0 && wetness > 0.6) {
		// rain drops spreading rings on the water
		vec2 cell = floor(wpos.xz * 3.6);
		vec2 off = fract(wpos.xz * 3.6) - 0.5 - (vec2(hash2(cell), hash2(cell + 5.7)) - 0.5) * 0.6;
		float age = fract(TIME * 1.3 + hash2(cell + 2.1));
		float ring = sin((length(off) - age * 0.45) * 45.0) * smoothstep(0.08, 0.0, abs(length(off) - age * 0.45)) * (1.0 - age);
		flat_water.xy += normalize(off + 1e-4) * ring * 0.13 * (1.0 - smoothstep(8.0, 22.0, length(VERTEX)));
	}

	ALBEDO = col;
	NORMAL_MAP = mix(bumps, flat_water, max(puddle, damp * 0.5));
	ROUGHNESS = rough;
	SPECULAR = clamp(mix(0.35, 0.55, max(puddle, wetness)) * spec_var, 0.0, 1.0);
	AO = mix(1.0, texture(ground_ao, (wpos.xz - tile_origin + 4.0) / 520.0).r, ao_strength);
}
