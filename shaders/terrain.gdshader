shader_type spatial;
render_mode cull_back;
// Ground near the player: blends photographed materials by the land-cover class of each 4 m cell.
uniform sampler2DArray ground_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray ground_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D surf_map : filter_nearest, repeat_disable;
// Baked ambient occlusion for this tile (65 x 65, 8 m spacing), computed from the building massing.
uniform sampler2D ground_ao : hint_default_white, filter_linear, repeat_disable;
uniform float ao_strength = 0.85;
uniform vec2 tile_origin;

global uniform float wetness;

varying vec3 wpos;
varying vec3 wnormal;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnormal = NORMAL;
}

// surface class -> texture layer and tint
void material(int cls, out float layer, out vec3 tint, out float scale) {
	tint = vec3(1.0); scale = 4.0;
	if (cls == 1) { layer = 0.0; }
	else if (cls == 2) { layer = 1.0; tint = vec3(0.92); }
	else if (cls == 3) { layer = 2.0; tint = vec3(0.62, 0.7, 0.62); }
	else if (cls == 4) { layer = 3.0; scale = 3.0; }
	else if (cls == 5) { layer = 3.0; tint = vec3(0.6, 0.48, 0.36); }
	else if (cls == 6) { layer = 4.0; scale = 7.0; }
	else if (cls == 7) { layer = 5.0; tint = vec3(0.75, 0.85, 0.65); }
	else if (cls == 8) { layer = 2.0; tint = vec3(0.72, 0.62, 0.45); }
	else if (cls == 9) { layer = 1.0; tint = vec3(0.72, 0.72, 0.66); }
	else { layer = 3.0; tint = vec3(0.45, 0.5, 0.45); }
}

void fragment() {
	vec2 g = (wpos.xz - tile_origin) / 4.0;
	// a little noise hides the grid between neighbouring materials
	vec2 wob = texture(ground_color, vec3(wpos.xz / 23.0, 4.0)).rg - 0.2;
	g += wob * 0.9;
	vec2 base = floor(g);
	vec2 f = smoothstep(vec2(0.2), vec2(0.8), g - base);
	vec3 col = vec3(0.0);
	vec3 nm = vec3(0.0);
	float best = -1.0;
	float dom_layer = 0.0;
	float dom_scale = 4.0;
	vec3 dom_tint = vec3(1.0);
	for (int i = 0; i < 4; i++) {
		vec2 o = vec2(float(i % 2), float(i / 2));
		float w = mix(1.0 - f.x, f.x, o.x) * mix(1.0 - f.y, f.y, o.y);
		int cls = int(texture(surf_map, (base + o + 0.5) / 129.0).r * 255.0 + 0.5);
		float layer; vec3 tint; float scale;
		material(cls, layer, tint, scale);
		vec3 uvw = vec3(wpos.xz / scale, layer);
		col += textureGrad(ground_color, uvw, dFdx(wpos.xz) / scale, dFdy(wpos.xz) / scale).rgb * tint * w;
		nm += textureGrad(ground_normal, uvw, dFdx(wpos.xz) / scale, dFdy(wpos.xz) / scale).rgb * w;
		if (w > best) { best = w; dom_layer = layer; dom_scale = scale; dom_tint = tint; }
	}
	// micro-detail: the prevailing material sampled again at a much finer scale breaks up the tiling
	float far_m = smoothstep(18.0, 55.0, length(VERTEX));
	float ms = dom_scale * 0.23;
	vec3 muv = vec3(wpos.xz / ms, dom_layer);
	vec3 micro_c = textureGrad(ground_color, muv, dFdx(wpos.xz) / ms, dFdy(wpos.xz) / ms).rgb * dom_tint;
	vec3 micro_n = textureGrad(ground_normal, muv, dFdx(wpos.xz) / ms, dFdy(wpos.xz) / ms).rgb;
	float lum_ratio = clamp(dot(micro_c, vec3(0.2126, 0.7152, 0.0722)) / max(dot(col, vec3(0.2126, 0.7152, 0.0722)) * 0.55 + 0.04, 0.05), 0.62, 1.42);
	col *= mix(1.0, mix(1.0, lum_ratio, 0.55), 1.0 - far_m);
	vec2 slope = (nm.xy - 0.5) * 1.4 + (micro_n.xy - 0.5) * (1.0 - far_m);
	nm = mix(nm, normalize(vec3(slope, 1.0)) * 0.5 + 0.5, 0.55 * (1.0 - far_m));

	// broad tonal variation so large lawns and slopes do not tile visibly, plus a gentle warm/cool drift
	vec3 macro_s = texture(ground_color, vec3(wpos.xz / 137.0, 4.0)).rgb;
	col *= 0.72 + 1.1 * macro_s.g;
	col *= mix(vec3(0.94, 0.97, 1.04), vec3(1.05, 1.01, 0.93), smoothstep(0.38, 0.62, macro_s.r / max(macro_s.r + macro_s.b, 0.04)));

	float rough = clamp(0.95 - 0.1 * (lum_ratio - 1.0) * (1.0 - far_m), 0.84, 0.98);
	// rain: wet ground darkens and takes on a soft sheen
	float wet_f = clamp((wetness - 0.12) / 0.88, 0.0, 1.0);
	ALBEDO = col * mix(1.0, 0.78, wet_f);
	NORMAL_MAP = nm;
	ROUGHNESS = mix(rough, 0.55, wet_f);
	SPECULAR = mix(0.15, 0.4, wet_f);
	AO = mix(1.0, texture(ground_ao, (wpos.xz - tile_origin + 4.0) / 520.0).r, ao_strength);
}
