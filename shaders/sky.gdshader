shader_type sky;
render_mode use_half_res_pass;
// Clear air scattering sunlight (Rayleigh for the blue, Mie for the glare round the sun) and a layer of
// clouds marched in three dimensions that drifts at 30 m/s. The same cloud field casts the shadows that
// post_fx.glsl draws on the city, so keep the two in step.
uniform float clock = 0.0;
uniform float cover = 0.56;
uniform float brightness = 1.0;
uniform float fill = 2.0;          // the light the sky gives the city, compared with how bright it looks
uniform int cloud_steps = 14;      // march steps through the cloud layer (lowered on low graphics)

const vec3 BETA_R = vec3(0.0058, 0.0135, 0.0331);
const float BETA_M = 0.0045;
const vec3 WIND = vec3(27.0, 0.0, 13.0);
const float LOW = 1100.0;
const float HIGH = 1550.0;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	float sum = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 5; i++) {
		sum += amp * noise(p);
		p = mat2(vec2(1.6, 1.2), vec2(-1.2, 1.6)) * p;
		amp *= 0.5;
	}
	return sum;
}

float billow(vec3 p) {
	return noise(p.xz + p.y * vec2(0.73, -0.41)) * 0.65 + noise(p.xz * 2.7 - p.y * vec2(1.9, 1.1)) * 0.35;
}

float density(vec3 p) {
	p -= WIND * clock;
	float h = (p.y - LOW) / (HIGH - LOW);
	float base = fbm(p.xz / 1500.0);
	// flat bottoms, rounded tops
	float d = base - cover - h * h * 0.2 - smoothstep(0.12, 0.0, h) * 0.2;
	d += (billow(p / 240.0) - 0.5) * 0.17;
	return clamp(d * 6.0, 0.0, 1.0);
}

float airmass(float mu) {
	float zenith = degrees(acos(clamp(mu, 0.0, 1.0)));
	return 1.0 / (max(mu, 0.0) + 0.50572 * pow(max(96.07995 - zenith, 0.1), -1.6364));
}

vec3 sun_through(vec3 sun) {
	return exp(-(BETA_R * 8.0 + vec3(BETA_M * 1.2)) * airmass(sun.y) * 0.85);
}

vec3 air(vec3 dir, vec3 sun) {
	vec3 ext = BETA_R * 8.0 + vec3(BETA_M * 1.2);
	float m = airmass(max(dir.y, 0.0));
	float c = dot(dir, sun);
	float rayleigh = 0.0597 * (1.0 + c * c);
	const float G = 0.76;
	float mie = 0.1194 * (1.0 - G * G) * (1.0 + c * c) / ((2.0 + G * G) * pow(1.0 + G * G - 2.0 * G * c, 1.5));
	vec3 light = sun_through(sun) * (BETA_R * 8.0 * rayleigh + vec3(BETA_M * 1.2 * mie)) / ext * (1.0 - exp(-ext * m));
	light *= 17.0;
	// light scattered more than once whitens and cools the horizon
	float low = pow(1.0 - clamp(dir.y, 0.0, 1.0), 4.0);
	light = mix(light, vec3(dot(light, vec3(0.3, 0.5, 0.2))) * vec3(0.9, 0.99, 1.14), low * 0.55 * smoothstep(0.1, 0.4, sun.y));
	// near sunset the horizon on the sun's side burns orange and pink
	float dusk = 1.0 - smoothstep(0.08, 0.4, sun.y);
	float side = 0.35 + 0.65 * pow(max(dot(normalize(dir.xz + 1e-5), normalize(sun.xz)), 0.0), 2.0);
	light = mix(light, vec3(1.0, 0.42, 0.16) * side + vec3(0.14, 0.09, 0.16), dusk * low * 0.8);
	return light + vec3(0.012, 0.028, 0.065) * clamp(sun.y * 3.0, 0.0, 1.0);
}

// rgb = light coming from the clouds, a = how much of the sky behind still shows
vec4 clouds(vec3 eye, vec3 dir, vec3 sun) {
	if (dir.y < 0.02) {
		return vec4(0.0, 0.0, 0.0, 1.0);
	}
	float near = (LOW - eye.y) / dir.y;
	float far = (HIGH - eye.y) / dir.y;
	float span = min(far - near, 2200.0);
	const int STEPS = 14;
	int steps = clamp(cloud_steps, 2, STEPS);
	// fewer steps on low graphics take longer strides through the same cloud slab
	float step_len = span / float(steps);
	float t = near + step_len * hash(dir.xz * 731.0);
	vec3 sunlit = sun_through(sun) * vec3(1.0, 0.96, 0.9);
	vec3 shade = air(vec3(0.0, 1.0, 0.0), sun) * 1.1 + vec3(0.1, 0.11, 0.14) * clamp(sun.y * 2.0, 0.1, 1.0);
	float c = dot(dir, sun);
	float silver = 0.75 + 0.6 * pow(max(c, 0.0), 8.0);
	vec3 light = vec3(0.0);
	float left = 1.0;
	for (int i = 0; i < STEPS && left > 0.03; i++) {
		if (i >= steps) {
			break;
		}
		vec3 p = eye + dir * t;
		float d = density(p);
		if (d > 0.01) {
			float toward_sun = density(p + sun * 130.0) + density(p + sun * 330.0) * 0.6;
			vec3 here = sunlit * exp(-toward_sun * 1.5) * silver * 1.25 + shade * 0.8;
			float a = 1.0 - exp(-d * step_len * 0.011);
			light += here * a * left;
			left *= 1.0 - a;
		}
		t += step_len;
	}
	float fade = smoothstep(0.02, 0.2, dir.y);
	return vec4(light * fade, mix(1.0, left, fade));
}

void sky() {
	vec3 sun = LIGHT0_DIRECTION;
	if (AT_HALF_RES_PASS) {
		vec4 cl = clouds(POSITION, EYEDIR, sun);
		COLOR = cl.rgb;
		ALPHA = cl.a;
	} else {
		vec3 dir = EYEDIR;
		vec3 col = air(dir, sun);
		float c = dot(dir, sun);
		// compact sun disc with a soft, controlled aureole: bright enough to glow, never a white-out
		col += sun_through(sun) * smoothstep(0.99990, 0.99997, c) * 9.0;
		col += sun_through(sun) * vec3(1.0, 0.92, 0.8) * pow(max(c, 0.0), 420.0) * 0.55;
		col += sun_through(sun) * vec3(1.0, 0.85, 0.7) * pow(max(c, 0.0), 48.0) * 0.07;
		vec4 cl = HALF_RES_COLOR;
		col = col * cl.a + cl.rgb;
		// below the horizon: the dim colour of the ground
		vec3 ground = air(vec3(dir.x, 0.0, dir.z), sun) * vec3(0.32, 0.3, 0.27);
		col = mix(col, ground, smoothstep(0.0, -0.08, dir.y));
		COLOR = col * brightness * (AT_CUBEMAP_PASS ? fill : 1.0);
	}
}
