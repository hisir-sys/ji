shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Soft volumetric-style light cone under pendant lamps. UV.y runs 0 at the lamp to 1 at the
// wide bottom rim; alpha fades with distance from the lamp and softens along the cone silhouette.
uniform vec3 color : source_color = vec3(1.0, 0.82, 0.55);
uniform float strength = 0.16;

void fragment() {
	float v = UV.y;
	float through = 1.0 - clamp(v, 0.0, 1.0);
	float edge = pow(clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 1.35);
	float fall = pow(through, 1.7) * smoothstep(0.0, 0.08, v);
	float drift = 0.86 + 0.14 * sin(TIME * 0.55 + v * 7.0 + UV.x * 6.28);
	ALBEDO = color * strength * 2.0;
	ALPHA = clamp(edge * fall * drift, 0.0, 1.0);
}
