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

// chunky 3 x 5 pixel lettering: x runs 0..1 across the text, y 0..1 up; each character is a hashed glyph
float glyph_text(float x, float y, float col, float seed) {
	float inside = step(0.0, x) * step(x, 0.999) * step(0.0, y) * step(y, 0.999);
	float tx = x / 0.088;
	float ci = floor(tx) + inside;
	float cx = fract(tx);
	float cxf = cx / 0.78 * 3.0;
	float fy5 = y * 5.0;
	float bit = step(0.44, hash(vec3(ci * 5.0 + floor(cxf), floor(fy5) + 1.0, col + seed * 7.0)));
	float in_cell = step(cx, 0.78) * step(0.16, fract(cxf)) * step(fract(cxf), 0.96) * step(0.14, fract(fy5)) * step(fract(fy5), 0.9);
	return bit * in_cell * inside;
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
			// an air-conditioning box brackets some windows: louvred metal with a shadow beneath
			if (!shop && !lobby && !door && !garage && style != 5 && style != 9 && hash(vec3(col + 5.0, fl + 13.0, seed)) > 0.74) {
				vec2 ap = vec2(fx - win.x * 0.18, wy + 0.52);
				float ac = box(ap.x, -0.34, 0.34, px.x) * box(ap.y, -0.2, 0.2, px.y);
				float louvres = mix(0.5, step(0.5, fract(ap.y * 24.0)), clamp(px.y * 16.0 - 0.2, 0.0, 1.0));
				vec3 ac_col = mix(vec3(0.34, 0.35, 0.35), vec3(0.46, 0.43, 0.37), hash(vec3(col, seed, 21.0)));
				ac_col *= (0.78 + 0.22 * louvres) * (0.8 + 0.25 * smoothstep(-0.2, 0.2, ap.y));
				wall *= 1.0 - 0.32 * box(ap.x - 0.03, -0.36, 0.37, px.x) * box(ap.y, -0.34, -0.19, px.y);
				wall = mix(wall, ac_col, ac);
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
				float gcell = floor(hit.x * 4.0);
				vec3 goods = 0.5 + 0.5 * cos(6.2831 * (vec3(0.0, 0.33, 0.66) + hash(vec3(gcell, floor(hit.y * 2.2), seed))));
				// packets in a row with thin gaps between them read as stocked shelves, not a flat stripe
				float goods_gap = 0.5 + 0.5 * step(0.2, fract(hit.x * 8.0 + hash(vec3(gcell, seed, 15.0))));
				inner = mix(inner * 1.3, goods * 0.46 * goods_gap, shelf * step(hit.y, 1.9));
				// a shop counter stands just in front of the back wall, silhouetted against the lit shelves
				float tc = 1.5;
				float cy = yy + ray.y * tc;
				float cx = q.x + ray.x * tc;
				float counter = step(tc, t) * (1.0 - smoothstep(0.94, 1.0, abs(cx))) * (1.0 - smoothstep(1.0, 1.06, cy)) * step(0.0, cy);
				vec3 counter_col = mix(vec3(0.11, 0.075, 0.055), vec3(0.07, 0.12, 0.13), r2);
				counter_col *= 0.72 + 0.45 * step(0.93, cy);              // lighter counter top
				inner = mix(inner, counter_col, counter);
				// ceiling lamps: small bright discs in a row, picked out by the night glow
				float ceil_hit = step(ty, tx) * step(ty, room) * step(0.0, ray.y);
				vec2 lp = fract(vec2(hit.x, hit.z) / 0.8) - 0.5;
				float bulb = ceil_hit * (1.0 - smoothstep(0.07, 0.17, length(lp))) * clamp(t / 1.5, 0.0, 1.0);
				inner += vec3(1.0, 0.85, 0.62) * bulb * 1.6;
			}

			vec3 pane_col = inner * 0.22 + vec3(0.05, 0.075, 0.1);
			if (style == 5) pane_col = paint * 0.55 * (0.85 + 0.3 * r1);
			if (style == 9) pane_col = vec3(0.05, 0.07, 0.09);
			float blind = (r1 > 0.45 && !shop && !lobby && style != 5 && style != 9) ? step(win.y - r2 * win.y * 0.7, q.y) : 0.0;
			// half-lowered blinds on some upper windows, with faint slat lines that fade out with distance
			float slats = mix(0.5, step(0.5, fract(q.y * 20.0)), clamp(px.y * 14.0 - 0.2, 0.0, 1.0));
			pane_col = mix(pane_col, mix(vec3(0.5, 0.46, 0.38), vec3(0.62, 0.62, 0.6), r2) * (0.86 + 0.14 * slats), blind);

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
				float s_id = hash(vec3(col * 3.0, seed, 5.0));
				float s_id2 = hash(vec3(col + 17.0, seed * 1.7, 5.0));
				// bold high-street palette: red, teal, mustard, navy, green, orange, cream, magenta
				float pick = floor(s_id * 8.0);
				vec3 sc = vec3(0.62, 0.07, 0.05);
				sc = mix(sc, vec3(0.03, 0.36, 0.38), step(0.5, pick));
				sc = mix(sc, vec3(0.68, 0.48, 0.07), step(1.5, pick));
				sc = mix(sc, vec3(0.05, 0.10, 0.30), step(2.5, pick));
				sc = mix(sc, vec3(0.07, 0.30, 0.12), step(3.5, pick));
				sc = mix(sc, vec3(0.72, 0.28, 0.04), step(4.5, pick));
				sc = mix(sc, vec3(0.72, 0.65, 0.50), step(5.5, pick));
				sc = mix(sc, vec3(0.48, 0.07, 0.32), step(6.5, pick));
				float pick2 = floor(hash(vec3(col * 5.0 + 3.0, seed, 9.0)) * 7.0);
				vec3 sc2 = vec3(0.12, 0.50, 0.55);
				sc2 = mix(sc2, vec3(0.75, 0.50, 0.08), step(0.5, pick2));
				sc2 = mix(sc2, vec3(0.68, 0.10, 0.08), step(1.5, pick2));
				sc2 = mix(sc2, vec3(0.08, 0.14, 0.36), step(2.5, pick2));
				sc2 = mix(sc2, vec3(0.10, 0.36, 0.16), step(3.5, pick2));
				sc2 = mix(sc2, vec3(0.82, 0.36, 0.06), step(4.5, pick2));
				sc2 = mix(sc2, vec3(0.78, 0.72, 0.58), step(5.5, pick2));
				// lettering contrasts with the board: cream on dark paint, near-black on pale paint
				vec3 lc = mix(vec3(0.93, 0.89, 0.78), vec3(0.055, 0.05, 0.045), step(0.42, (sc.r + sc.g + sc.b) * 0.3333));
				vec3 lc2 = mix(vec3(0.93, 0.89, 0.78), vec3(0.055, 0.05, 0.045), step(0.42, (sc2.r + sc2.g + sc2.b) * 0.3333));
				float sign_layout = floor(s_id2 * 3.0);            // 0 lettered band, 1 emblem, 2 split panels
				float bw = max(cw - 0.36, 0.01);
				float su = (fx + cw * 0.5 - 0.18) / bw;        // 0..1 across the board
				float sv = (fy - (fh - 0.82)) / 0.62;          // 0..1 up the board
				float border = sign_band * (1.0 - box(fx, -cw * 0.5 + 0.26, cw * 0.5 - 0.26, px.x) * box(fy, fh - 0.76, fh - 0.26, px.y));
				vec3 board = sign_layout > 1.5 ? mix(sc, sc2, step(0.5, su)) : (sign_layout > 0.5 ? sc * 0.18 + vec3(0.015) : sc * 0.85);
				vec3 trim_col = sign_layout > 1.5 ? mix(lc, lc2, step(0.5, su)) : (sign_layout > 0.5 ? mix(sc, vec3(1.0), 0.3) : lc);
				vec3 text_col = sign_layout > 1.5 ? mix(lc, lc2, step(0.5, su)) : (sign_layout > 0.5 ? mix(sc, vec3(1.0, 0.97, 0.9), 0.45) : lc);
				// text strip: middle of the band, beside the emblem, or across both split panels
				float lx0 = sign_layout > 1.5 ? 0.07 : (sign_layout > 0.5 ? 0.36 : 0.05);
				float lx1 = sign_layout > 1.5 ? 0.93 : 0.95;
				float ly0 = sign_layout > 0.5 && sign_layout < 1.5 ? 0.30 : 0.24;
				float ly1 = sign_layout > 0.5 && sign_layout < 1.5 ? 0.70 : 0.76;
				float letters = glyph_text((su - lx0) / (lx1 - lx0), (sv - ly0) / (ly1 - ly0), col, seed) * detail;
				// emblem: a bright ring and diamond on the dark board
				vec2 ep = vec2((fx + cw * 0.5 - 0.56) / 0.22, (fy - (fh - 0.51)) / 0.22);
				float er = length(ep);
				float emblem = (1.0 - smoothstep(0.07, 0.02, abs(er - 0.82))) + (1.0 - smoothstep(0.05, 0.01, abs(abs(ep.x) + abs(ep.y) - 0.42)));
				emblem *= clamp(1.0 - (er - 1.05) * 4.0, 0.0, 1.0) * detail * step(1.5, sign_layout) * step(sign_layout, 2.5);
				// split divider and pinstripes on the twin-panel signs
				float divider = box(su, 0.485, 0.515, px.x / bw) * box(fy, fh - 0.82, fh - 0.2, px.y) * step(1.5, sign_layout);
				float pins = (box(sv, 0.06, 0.09, px.y / 0.62) + box(sv, 0.91, 0.94, px.y / 0.62)) * step(1.5, sign_layout)
						* box(fx, -cw * 0.5 + 0.18, cw * 0.5 - 0.18, px.x);
				wall = mix(wall, board, sign_band);
				wall = mix(wall, trim_col, max(border, max(divider, pins * 0.8)));
				wall = mix(wall, text_col, max(letters, emblem));
				// neon: letters and frame light up and colour spills onto the wall below at night
				vec3 neon = mix(sc, vec3(1.0), 0.35);
				float under = box(fx, -cw * 0.5 + 0.24, cw * 0.5 - 0.24, px.x) * smoothstep(fh - 1.04, fh - 0.84, fy) * (1.0 - smoothstep(fh - 0.84, fh - 0.82, fy));
				wall += neon * under * 0.07 * night_amount;
				emit += (text_col * max(letters, emblem) * 2.4 + trim_col * border * 1.1 + neon * (under * 0.35 + sign_band * 0.2)) * night_amount;

				// striped cloth awnings shade a good share of the shopfronts, with a soft shadow thrown on the glass below
				float aw_roll = hash(vec3(col + 23.0, seed, 3.0));
				if (aw_roll > 0.4) {
					float ax0 = -cw * 0.5 + 0.12;
					float ax1 = cw * 0.5 - 0.12;
					float awn = box(fx, ax0, ax1, px.x) * box(fy, fh - 1.12, fh - 0.84, px.y);
					float stripe = mix(step(0.5, fract((fx - ax0) / 0.32)), 0.5, clamp(px.x * 3.5 - 0.2, 0.0, 1.0));
					vec3 aw_col = mix(mix(sc, vec3(0.9, 0.87, 0.78), 0.3), mix(sc2, vec3(0.9, 0.87, 0.78), 0.62), stripe);
					aw_col *= mix(0.66, 1.0, smoothstep(fh - 1.12, fh - 0.84, fy));      // the hanging hem sits in shade
					aw_col *= 1.0 - 0.28 * box(fy, fh - 1.12, fh - 1.06, px.y);
					float under_shade = box(fx, ax0 - 0.05, ax1 + 0.05, px.x) * smoothstep(fh - 1.5, fh - 1.12, fy) * (1.0 - smoothstep(fh - 1.13, fh - 1.1, fy));
					wall *= 1.0 - 0.36 * under_shade;
					emit *= 1.0 - 0.5 * under_shade;
					emit *= 1.0 - awn;             // the cloth hides the glass behind it
					glass *= 1.0 - awn;
					wall = mix(wall, aw_col, awn);
				}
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
