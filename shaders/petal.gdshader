shader_type spatial;
render_mode cull_disabled;
// Cherry petals tumbling down, pink with the light coming through them.
void vertex() {
	vec3 rnd = COLOR.rgb;
	const float TOP = 4.6;
	vec3 at = VERTEX;
	at.y = mod(at.y - TIME * (0.3 + 0.3 * rnd.g), TOP);
	float fallen = 1.0 - at.y / TOP;
	at.x += sin(TIME * (0.7 + rnd.b) + rnd.r * 6.28) * 0.45 + fallen * 1.2;
	at.z += cos(TIME * (0.5 + rnd.r) + rnd.g * 6.28) * 0.45 + fallen * 0.5;
	float spin = TIME * (1.5 + 2.5 * rnd.b) + rnd.r * 6.28;
	vec3 u = normalize(vec3(cos(spin), sin(spin * 0.7) * 0.6, sin(spin)));
	vec3 v = normalize(cross(u, vec3(sin(spin * 0.5), 1.0, cos(spin * 0.8))));
	VERTEX = at + (u * UV.x + v * UV.y * 0.7) * 0.03;
	NORMAL = normalize(cross(u, v));
}

void fragment() {
	if (length(UV) > 1.0) discard;
	ALBEDO = mix(vec3(0.85, 0.42, 0.52), vec3(0.95, 0.72, 0.76), UV.x * 0.5 + 0.5);
	ROUGHNESS = 0.7;
	SPECULAR = 0.2;
	BACKLIGHT = vec3(0.6, 0.3, 0.35);
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
}
