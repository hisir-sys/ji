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
	for (int i = 0; i < 4; i++) {
		vec2 o = vec2(float(i % 2), float(i / 2));
		float w = mix(1.0 - f.x, f.x, o.x) * mix(1.0 - f.y, f.y, o.y);
		int cls = int(texture(surf_map, (base + o + 0.5) / 129.0).r * 255.0 + 0.5);
		float layer; vec3 tint; float scale;
		material(cls, layer, tint, scale);
		vec3 uvw = vec3(wpos.xz / scale, layer);
		col += textureGrad(ground_color, uvw, dFdx(wpos.xz) / scale, dFdy(wpos.xz) / scale).rgb * tint * w;
		nm += textureGrad(ground_normal, uvw, dFdx(wpos.xz) / scale, dFdy(wpos.xz) / scale).rgb * w;
	}
	// broad tonal variation so large lawns and slopes do not tile visibly
	col *= 0.72 + 1.1 * texture(ground_color, vec3(wpos.xz / 137.0, 4.0)).g;
	// rain: wet ground darkens and takes on a soft sheen
	float wet_f = clamp((wetness - 0.12) / 0.88, 0.0, 1.0);
	ALBEDO = col * mix(1.0, 0.78, wet_f);
	NORMAL_MAP = nm;
	ROUGHNESS = mix(0.95, 0.55, wet_f);
	SPECULAR = mix(0.15, 0.4, wet_f);
	AO = mix(1.0, texture(ground_ao, (wpos.xz - tile_origin + 4.0) / 520.0).r, ao_strength);
}
