shader_type canvas_item;
// The camera: a little colour fringing towards the corners, fine grain and a soft vignette.
uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform float grain = 0.028;
uniform float fringe = 0.0016;
uniform float vignette = 0.3;

void fragment() {
	vec2 from_middle = SCREEN_UV - 0.5;
	float edge = dot(from_middle, from_middle);
	vec2 shift = from_middle * edge * fringe * 6.0;
	vec3 col = vec3(textureLod(screen, SCREEN_UV - shift, 0.0).r, textureLod(screen, SCREEN_UV, 0.0).g,
			textureLod(screen, SCREEN_UV + shift, 0.0).b);
	float n = fract(sin(dot(FRAGCOORD.xy + vec2(fract(TIME * 7.0) * 917.0, 0.0), vec2(12.9898, 78.233))) * 43758.5453) - 0.5;
	col += n * grain * (1.0 - dot(col, vec3(0.3, 0.6, 0.1)) * 0.6);
	col *= 1.0 - vignette * smoothstep(0.12, 0.55, edge);
	COLOR = vec4(col, 1.0);
}
