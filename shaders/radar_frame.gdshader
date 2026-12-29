shader_type canvas_item;
// GTA V-style radar frame: soft drop shadow, thick dark rounded border and a fine white inner
// highlight drawn over the square map corners. The inside of the rounded rectangle stays transparent.

uniform vec2 map_size = vec2(280.0, 170.0);
uniform float pad = 14.0;
uniform float corner_radius = 11.0;
uniform float frame_width = 4.5;
uniform vec4 frame_color : source_color = vec4(0.035, 0.038, 0.048, 0.94);
uniform vec4 highlight_color : source_color = vec4(1.0, 1.0, 1.0, 0.30);
uniform vec4 shadow_color : source_color = vec4(0.0, 0.0, 0.0, 0.55);

float rounded_box(vec2 p, vec2 half_size, float r) {
	vec2 q = abs(p) - half_size + vec2(r);
	return min(max(q.x, q.y), 0.0) + length(max(q, vec2(0.0))) - r;
}

vec4 over(vec4 dst, vec4 src) {
	float a = src.a + dst.a * (1.0 - src.a);
	vec3 rgb = (src.rgb * src.a + dst.rgb * dst.a * (1.0 - src.a)) / max(a, 0.0001);
	return vec4(rgb, a);
}

void fragment() {
	vec2 full = map_size + vec2(pad * 2.0);
	vec2 p = UV * full - vec2(pad) - map_size * 0.5;
	float aa = 0.8;
	float d = rounded_box(p, map_size * 0.5, corner_radius);
	// soft drop shadow around the outside, nudged down and to the right
	vec2 shifted = p - vec2(1.0, 3.0);
	float ds = rounded_box(shifted, map_size * 0.5, corner_radius);
	float shadow = exp(-max(ds, 0.0) / 4.0) * smoothstep(-1.0, 1.0, ds);
	// 1 inside the rounded map rectangle, 0 outside
	float shape = 1.0 - smoothstep(-aa, aa, d);
	// the open map window inside the border
	float hole = 1.0 - smoothstep(-frame_width - aa, -frame_width + aa, d);
	float frame = clamp(shape - hole, 0.0, 1.0);
	// thin white highlight running along the inner edge of the dark border
	float highlight = 1.0 - smoothstep(0.25, 0.95, abs(d + frame_width - 1.15));
	// corners cut off the rounded rectangle are painted solid dark so no map pixel bleeds through them
	vec2 beyond = abs(p) - map_size * 0.5;
	float in_rect = 1.0 - smoothstep(-0.75, 0.75, max(beyond.x, beyond.y));
	float cut = (1.0 - shape) * in_rect;
	vec4 col = vec4(shadow_color.rgb, clamp(shadow, 0.0, 1.0) * shadow_color.a * (1.0 - shape));
	float frame_alpha = mix(frame * frame_color.a, 1.0, cut);
	col = over(col, vec4(frame_color.rgb, frame_alpha));
	col = over(col, vec4(highlight_color.rgb, highlight * highlight_color.a * shape));
	COLOR = col;
}
