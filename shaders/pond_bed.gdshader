shader_type spatial;
render_mode cull_back;
// Stones on the pond floor and the bright, shifting net of light that the ripples focus onto them.
global uniform float night_amount;
uniform sampler2D gravel : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float level = 0.0;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec2 hash22(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.xx + q.yz) * q.zy);
}

// distance between the two nearest of a set of drifting points: small on the cell borders
float net(vec2 p, float t) {
	vec2 cell = floor(p);
	float one = 8.0;
	float two = 8.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 c = cell + vec2(float(i), float(j));
			vec2 r = hash22(c);
			vec2 at = c + 0.5 + 0.42 * sin(t * (0.6 + r) + r * 6.28);
			float d = distance(p, at);
			if (d < one) {
				two = one;
				one = d;
			} else if (d < two) {
				two = d;
			}
		}
	}
	return two - one;
}

void fragment() {
	float under = level - wpos.y;
	vec3 stones = texture(gravel, wpos.xz * 0.95).rgb * vec3(0.62, 0.64, 0.5);
	// wet and darker below the line, with weed in the deeper parts
	stones *= mix(1.0, 0.6, smoothstep(-0.05, 0.1, under));
	stones = mix(stones, stones * vec3(0.55, 0.75, 0.4), smoothstep(0.6, 1.4, under));
	float a = 1.0 - smoothstep(0.0, 0.22, net(wpos.xz * 2.1, TIME * 0.9));
	float b = 1.0 - smoothstep(0.0, 0.3, net(wpos.xz * 1.3 + 7.3, -TIME * 0.7));
	float light = (a * 0.7 + b * 0.45) * smoothstep(0.03, 0.2, under) * exp(-max(under, 0.0) * 0.6);
	ALBEDO = stones * (1.0 + light * 2.2 * (1.0 - night_amount));
	ROUGHNESS = 0.85;
	SPECULAR = 0.2;
}
