shader_type spatial;
render_mode cull_back;
// Building walls: real wall textures with windows, reveals, rooms, shopfronts and doors drawn per pixel.
// Stone, brick, siding and stucco are ray-marched into (parallax occlusion) using the depth in wall_rough.g.
// UV = metres along the wall / above the ground floor. UV2 = wall length / wall height.
// COLOR = paint colour, alpha = random seed. CUSTOM0 = style, texture layer, ground floor kind, floor height.

uniform sampler2DArray wall_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray wall_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2DArray wall_rough : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float layer_luma[10];
uniform float relief[10];          // metres from the face to the deepest joint
uniform int parallax_steps = 28;   // ray-march steps for parallax occlusion (lowered on low graphics)
global uniform float night_amount;
global uniform float wetness;

varying flat vec4 info;

void vertex() {
	info = CUSTOM0;
}

float hash(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1137, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

// filtered box: 1 inside [lo, hi], softened by the pixel footprint
float box(float x, float lo, float hi, float w) {
	return clamp((x - lo) / w + 0.5, 0.0, 1.0) * clamp((hi - x) / w + 0.5, 0.0, 1.0);
}

void fragment() {
	int style = int(info.x + 0.5);
	float layer = info.y;
	int ground = int(info.z + 0.5);
	float fh = max(info.w, 2.5);
	float seed = floor(COLOR.a * 255.0 + 0.5);
	bool trim_only = style >= 20;

	vec2 p = UV;
	float len = UV2.x;
	float top = UV2.y;
	vec2 px = max(fwidth(p), vec2(0.001));

	int li = int(layer + 0.5);
	float scale = layer > 2.5 && layer < 4.5 ? 2.4 : 3.2;
	vec2 tuv = vec2(p.x, -p.y) / scale;        // texture upright on the wall
	vec2 tdx = dFdx(tuv);
	vec2 tdy = dFdy(tuv);
	vec3 v = vec3(dot(VIEW, TANGENT), dot(VIEW, BINORMAL), dot(VIEW, NORMAL));    // right, up, out of the wall
	float depth_m = trim_only ? 0.0 : relief[li];
	float fade = 1.0 - smoothstep(16.0, 28.0, -VERTEX.z);
	if (depth_m > 0.0 && fade > 0.0) {
		int max_steps = clamp(parallax_steps, 4, 28);
		float steps = mix(float(max_steps), float(max_steps) * 0.36, clamp(v.z, 0.0, 1.0));
		float step_d = 1.0 / steps;
		vec2 shift = vec2(-v.x, v.y) / max(v.z, 0.25) * depth_m * fade / scale * step_d;
		float ray = 0.0;
		float here = 1.0 - textureGrad(wall_rough, vec3(tuv, layer), tdx, tdy).g;
		float before = here;
		for (int i = 0; i < 28; i++) {
			if (i >= max_steps || ray >= here) break;
			before = here - ray;
			tuv += shift;
			ray += step_d;
			here = 1.0 - textureGrad(wall_rough, vec3(tuv, layer), tdx, tdy).g;
		}
		// meet the surface between the last two steps
		float after = here - ray;
		if (ray > 0.0 && before > after) tuv -= shift * clamp(-after / (before - after), 0.0, 1.0);
	}
	vec3 tex = textureGrad(wall_color, vec3(tuv, layer), tdx, tdy).rgb;
	float luma = dot(tex, vec3(0.2126, 0.7152, 0.0722)) / max(layer_luma[li], 0.02);
	vec3 paint = COLOR.rgb * COLOR.rgb * (COLOR.rgb * 0.3 + 0.7);       // sRGB to linear
	vec3 wall = (li == 3 || li == 4) ? tex * mix(vec3(1.0), paint * 1.6, step(paint.r, 0.9)) : paint * mix(1.0, luma, 0.65);
	vec2 rh = textureGrad(wall_rough, vec3(tuv, layer), tdx, tdy).rg;
	float rough = rh.r;
	vec3 nmap = textureGrad(wall_normal, vec3(tuv, layer), tdx, tdy).rgb;
	// the joints get less of the sky
	wall *= 1.0 - clamp(depth_m * 9.0, 0.0, 0.34) * (1.0 - rh.g);
	float metal = 0.0;
	float spec = 0.35;
	vec3 emit = vec3(0.0);
	float glass = 0.0;

	// sun-faded patches, rain streaks, grime and contact shadow
	float blotch = mix(hash(vec3(floor(p.x * 0.55), floor(p.y * 0.7), seed + 11.0)), hash(vec3(floor(p.x * 1.9), floor(p.y * 2.3), seed)), 0.4);
	wall *= 0.92 + 0.14 * mix(blotch, 0.5, clamp(px.x * 1.2, 0.0, 1.0));
	wall *= 1.0 - 0.16 * smoothstep(1.6, 0.0, top - p.y) * hash(vec3(floor(p.x * 2.2), seed, 8.0));
	float streak = hash(vec3(floor(p.x * 3.0), seed, 1.0));
	wall *= 0.93 + 0.07 * mix(streak, 0.5, clamp(px.x * 3.0, 0.0, 1.0));
	wall *= mix(0.62, 1.0, smoothstep(-0.3, 1.6, p.y));

	if (!trim_only && style != 8) {
		float spacing = 2.3;
		vec2 win = vec2(1.1, 1.75);
		float sill = 0.8;
		vec3 frame_col = vec3(0.78, 0.76, 0.71);
		if (style == 1) { spacing = 2.8; win = vec2(1.75, 1.45); sill = 0.95; }
		else if (style == 2) { spacing = 2.6; win = vec2(1.3, 1.7); sill = 0.85; }
		else if (style == 3) { spacing = 2.3; win = vec2(1.15, 1.9); sill = 0.8; frame_col = vec3(0.06, 0.06, 0.055); }
		else if (style == 4) { spacing = 2.7; win = vec2(1.7, 2.45); sill = 0.75; frame_col = vec3(0.09, 0.085, 0.08); }
		else if (style == 5) { spacing = 1.55; win = vec2(1.47, fh - 0.55); sill = 0.5; frame_col = vec3(0.12, 0.14, 0.15); }
		else if (style == 6) { spacing = 5.5; win = vec2(3.6, 1.3); sill = 2.6; frame_col = vec3(0.2, 0.22, 0.23); }
		else if (style == 7) { spacing = 3.8; win = vec2(1.6, 3.2); sill = 1.0; frame_col = vec3(0.2, 0.18, 0.15); }
		else if (style == 9) { spacing = 1.7; win = vec2(1.05, 2.1); sill = 0.9; frame_col = vec3(0.3, 0.3, 0.3); }

		float n = max(1.0, floor((len - 0.25) / spacing));
		float cw = len / n;
		float col = floor(p.x / cw);
		float fx = p.x - col * cw - cw * 0.5;           // metres from the middle of the bay
		float fl = floor(p.y / fh);
		float fy = p.y - fl * fh;
		win.x = min(win.x, cw - 0.22);
		bool fits = len > 1.0 && win.x > 0.35 && p.y > 0.0 && (fl * fh + sill + win.y) < top - 0.15;
		bool shop = fl < 0.5 && ground == 1;
		bool house_ground = fl < 0.5 && ground == 2;
		bool lobby = fl < 0.5 && ground == 3;
		float door_cell = mod(seed, n);
		bool door = false;
		bool garage = false;

		if (shop && len > 1.6 && p.y > 0.0) {
			win = vec2(cw - 0.34, fh - 1.25); sill = 0.35; frame_col = vec3(0.05, 0.05, 0.05); fits = fh < top + 0.2;
		} else if (lobby && len > 1.6 && p.y > 0.0) {
			win = vec2(cw - 0.3, fh - 0.55); sill = 0.1; fits = fh < top + 0.2;
		} else if (house_ground && len > 2.6 && p.y > 0.0) {
			if (abs(col - door_cell) < 0.5) {
				door = true; win = vec2(1.05, 2.35); sill = 0.0;
			} else if (cw > 2.0 && mod(col + seed, 2.0) < 1.0) {
				garage = true; win = vec2(min(2.6, cw - 0.3), 2.3); sill = 0.0;
			} else {
				sill = 1.0; win.y = 1.35;
			}
			fits = 2.4 < top + 0.2;
		}

		if (fits) {
			float wy = fy - sill;
			float inside = box(fx, -win.x * 0.5, win.x * 0.5, px.x) * box(wy, 0.0, win.y, px.y);
			float casing = box(fx, -win.x * 0.5 - 0.11, win.x * 0.5 + 0.11, px.x) * box(wy, -0.1, win.y + 0.16, px.y);
			bool ornate = style == 0 || style == 2 || style == 7;
			vec3 casing_col = ornate ? vec3(0.8, 0.78, 0.72) : wall * 1.18;
			if (style != 5 && !shop && !lobby) {
				wall = mix(wall, casing_col, casing * (ornate ? 1.0 : 0.6));
				float hood = box(fx, -win.x * 0.5 - 0.18, win.x * 0.5 + 0.18, px.x) * box(wy, win.y + 0.12, win.y + 0.26, px.y);
				float ledge = box(fx, -win.x * 0.5 - 0.16, win.x * 0.5 + 0.16, px.x) * box(wy, -0.16, -0.05, px.y);
				float shade = box(fx, -win.x * 0.5 - 0.16, win.x * 0.5 + 0.16, px.x) * box(wy, -0.34, -0.16, px.y);
				wall = mix(wall, casing_col * 1.08, max(ledge, ornate ? hood : 0.0));
				wall *= 1.0 - 0.35 * shade;
			}

			// recessed glass: shift the look-up along the view ray to show the reveal
			float vz = max(v.z, 0.18);
			float depth = door || garage ? 0.12 : (style == 5 ? 0.04 : 0.2);
			vec2 q = vec2(fx, wy) - v.xy / vz * depth;
			float pane = box(q.x, -win.x * 0.5, win.x * 0.5, px.x) * box(q.y, 0.0, win.y, px.y);
			vec3 reveal = casing_col * (q.y > win.y ? 0.35 : 0.6);

			float edge = 0.07;
			float fr = 1.0 - box(q.x, -win.x * 0.5 + edge, win.x * 0.5 - edge, px.x) * box(q.y, edge, win.y - edge, px.y);
			if (style <= 2 && !shop && !door && !garage) {
				fr = max(fr, box(q.y, win.y * 0.52, win.y * 0.52 + 0.07, px.y));
				if (win.x > 1.5) fr = max(fr, box(q.x, -0.035, 0.035, px.x));
			}
			if (style == 3 || style == 7) {
				fr = max(fr, max(box(q.x, -0.025, 0.025, px.x), box(q.y, win.y * 0.62, win.y * 0.62 + 0.05, px.y)));
			}

			// a simple room behind the glass
			float r1 = hash(vec3(col, fl, seed));
			float r2 = hash(vec3(fl, seed, col + 7.0));
			vec3 ray = -v / vz;                     // per metre of depth
			float room = 3.2;
			float tx = ray.x > 0.0 ? (cw * 0.5 - q.x) / max(ray.x, 1e-3) : (-cw * 0.5 - q.x) / min(ray.x, -1e-3);
			float yy = q.y + sill;
			float ty = ray.y > 0.0 ? (fh - yy) / max(ray.y, 1e-3) : -yy / min(ray.y, -1e-3);
			float t = min(room, min(tx, ty));
			vec3 hit = vec3(q.x + ray.x * t, yy + ray.y * t, t);
			vec3 paint_in = mix(vec3(0.45, 0.4, 0.33), vec3(0.3, 0.36, 0.42), r2);
			vec3 inner = paint_in * (ty < tx && ty < room ? (ray.y > 0.0 ? 0.75 : 0.3) : (tx < room ? 0.45 : 0.6));
			inner *= 1.0 - 0.55 * (t / room);
			if (t >= room - 0.01 && abs(hit.x - (r1 - 0.5)) < 0.55 && hit.y < 1.0 + r2) inner *= 0.45;   // furniture
			if (shop) {
				float shelf = step(0.5, fract(hit.y * 2.2)) * step(t, room);
				vec3 goods = 0.5 + 0.5 * cos(6.2831 * (vec3(0.0, 0.33, 0.66) + hash(vec3(floor(hit.x * 4.0), floor(hit.y * 2.2), seed))));
				inner = mix(inner * 1.3, goods * 0.35, shelf * step(hit.y, 1.9));
			}

			vec3 pane_col = inner * 0.22 + vec3(0.05, 0.075, 0.1);
			if (style == 5) pane_col = paint * 0.55 * (0.85 + 0.3 * r1);
			if (style == 9) pane_col = vec3(0.05, 0.07, 0.09);
			float blind = (r1 > 0.45 && !shop && !lobby && style != 5 && style != 9) ? step(win.y - r2 * win.y * 0.7, q.y) : 0.0;
			pane_col = mix(pane_col, mix(vec3(0.5, 0.46, 0.38), vec3(0.62, 0.62, 0.6), r2), blind);

			float lit = step(hash(vec3(col, fl + 31.0, seed)), shop || lobby ? 0.75 : (style >= 4 && style <= 5 ? 0.45 : 0.33));
			vec3 glow = mix(vec3(1.0, 0.68, 0.34), vec3(0.75, 0.86, 1.0), step(0.82, hash(vec3(col + 3.0, fl, seed))));
			vec3 lamp = glow * lit * night_amount * (0.55 + inner * 1.6) * (blind > 0.5 ? 0.7 : 1.0) * (1.0 - fr);

			vec3 content = mix(pane_col, frame_col, fr);
			float g_amount = (1.0 - fr) * (1.0 - blind * 0.8);
			if (door) {
				vec3 dc = 0.5 + 0.45 * cos(6.2831 * (vec3(0.0, 0.33, 0.66) + hash(vec3(seed, 3.0, 1.0))));
				float panel = box(abs(q.x), 0.08, 0.38, px.x) * (box(q.y, 0.25, 0.95, px.y) + box(q.y, 1.15, 1.8, px.y));
				content = dc * 0.22 * (1.0 - panel * 0.3);
				content = mix(content, vec3(0.02, 0.03, 0.04), box(abs(q.x), 0.0, 0.33, px.x) * box(q.y, 1.95, 2.2, px.y));
				g_amount = 0.0; lamp = vec3(0.0);
			} else if (garage) {
				float slat = smoothstep(0.0, 0.12, abs(fract(q.y * 2.6) - 0.5));
				content = mix(casing_col * 0.82, wall * 0.9, hash(vec3(seed, 9.0, 2.0))) * mix(0.75, 1.0, mix(slat, 1.0, clamp(px.y * 4.0, 0.0, 1.0)));
				g_amount = 0.0; lamp = vec3(0.0);
			}
			vec3 opening = mix(reveal, content, pane);

			float detail = 1.0 - smoothstep(0.28, 0.75, max(px.x / win.x, px.y / win.y));
			float cover = clamp(win.x / cw, 0.0, 1.0) * clamp(win.y / fh, 0.0, 1.0);
			float mixw = mix(cover, inside, detail);
			opening = mix(style == 5 ? paint * 0.5 : vec3(0.05, 0.065, 0.08), opening, detail);
			wall = mix(wall, opening, mixw);
			glass = mixw * mix(0.8, pane * g_amount, detail);
			emit = lamp * pane * inside * detail * 1.6 + (1.0 - detail) * cover * night_amount * vec3(1.0, 0.7, 0.4) * 0.35;

			if (shop) {
				float sign_band = box(fx, -cw * 0.5 + 0.18, cw * 0.5 - 0.18, px.x) * box(fy, fh - 0.82, fh - 0.2, px.y);
				vec3 sc = 0.5 + 0.5 * cos(6.2831 * (vec3(0.0, 0.33, 0.66) + hash(vec3(col * 3.0, seed, 5.0))));
				float letters = step(0.45, hash(vec3(floor((fx + cw) * 7.0), col, seed))) * box(fy, fh - 0.66, fh - 0.36, px.y)
						* box(fx, -cw * 0.3, cw * 0.3, px.x) * detail;
				wall = mix(wall, sc * 0.28, sign_band);
				wall = mix(wall, vec3(0.85), letters);
				emit += (letters * vec3(1.0, 0.85, 0.6) * 2.0 + sign_band * sc * 0.25) * night_amount;
			}
		}
		if (style == 5) {
			float spandrel = box(fy, fh - 0.28, fh + 0.1, px.y);
			wall = mix(wall, paint * 0.25, spandrel * 0.85);
			glass *= 1.0 - spandrel * 0.6;
		}
		if (style != 5 && ground != 4) {
			// belt course between the ground floor and the rest
			wall = mix(wall, vec3(0.7, 0.68, 0.62), box(p.y, fh - 0.12, fh + 0.04, px.y) * step(fh + 0.5, top) * (style == 6 ? 0.0 : 0.85));
		}
	} else if (trim_only) {
		rough = 0.7;
		nmap = vec3(0.5, 0.5, 1.0);
	}

	// panes are never perfectly flat or clean, so neighbouring ones mirror the sky differently
	float pane_id = hash(vec3(floor(p.x / 2.3), floor(p.y / fh), seed + 3.0));
	rough = mix(rough, 0.03 + 0.09 * pane_id, glass);
	if (style == 5) { metal = glass * 0.9; spec = 0.6; wall *= mix(1.0, 0.82 + 0.36 * pane_id, glass); }
	else { metal = glass * (0.55 + 0.25 * pane_id); spec = mix(0.35, 0.8, glass); }
	nmap.xy += (vec2(pane_id, fract(pane_id * 7.0)) - 0.5) * 0.03 * glass;
	nmap = mix(nmap, vec3(0.5, 0.5, 1.0), glass);

	vec3 through = vec3(0.0);
	if (style == 21) {
		// canvas: striped on some buildings, and the sun glows through it
		float stripe = mix(step(0.5, fract(p.x / 0.56)), 0.5, clamp(px.x * 3.0 - 0.3, 0.0, 1.0));
		if (mod(seed, 2.0) < 1.0) wall = mix(wall, vec3(0.6, 0.57, 0.5), stripe);
		rough = 0.85;
		through = wall * 0.8;
	}

	// rain: wet walls darken (less on glass), turn glossier and show run-off streaks
	float wet_f = clamp((wetness - 0.12) / 0.88, 0.0, 1.0);
	wall *= mix(1.0 - 0.25 * wet_f, 1.0 - 0.06 * wet_f, glass);
	wall *= 1.0 - 0.10 * wet_f * streak;
	rough = mix(rough, max(0.08, rough * 0.4), wet_f * (1.0 - glass));
	spec = mix(spec, min(spec + 0.15, 0.8), wet_f * (1.0 - glass));

	ALBEDO = wall;
	BACKLIGHT = through;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = spec;
	NORMAL_MAP = nmap;
	NORMAL_MAP_DEPTH = 0.7;
	EMISSION = emit;
}
