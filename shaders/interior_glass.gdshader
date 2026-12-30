shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled;
// Real transparent glass: fresnel-weighted tint and sheen, crisp low-roughness highlights so the
// reflection probe / SSR light up the panes. UV sheen streaks read as polished shop glass.
uniform vec3 tint : source_color = vec3(0.72, 0.84, 0.88);
uniform float base_alpha = 0.1;
uniform float edge_alpha = 0.55;
uniform float sheen = 0.12;
uniform float gloss = 1.0;

void fragment() {
	float ndv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float fres = pow(1.0 - ndv, 3.5);
	// broad diagonal polish streaks from the pane UVs
	float band = fract(UV.x * 0.85 + UV.y * 0.45);
	float streak = smoothstep(0.0, 0.08, band) * smoothstep(0.3, 0.08, band) * 0.55;
	streak += smoothstep(0.0, 0.03, fract(UV.x * 0.85 + UV.y * 0.45 + 0.31)) * smoothstep(0.1, 0.03, fract(UV.x * 0.85 + UV.y * 0.45 + 0.31)) * 0.35;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	ALBEDO = tint;
	ALPHA = clamp(mix(base_alpha, edge_alpha, fres) + streak * sheen, 0.0, 0.85);
	ROUGHNESS = mix(0.12, 0.025, gloss);
	METALLIC = 0.0;
	SPECULAR = 0.95;
	EMISSION = vec3(0.75, 0.86, 0.95) * (streak * 0.08 + fres * 0.05);
}
