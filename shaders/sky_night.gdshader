shader_type sky;
// Clear night over the city: deep navy zenith, warm sodium light pollution hugging the horizon, three layers
// of pin-point stars with a faint dusty Milky Way, and a gibbous moon with soft halos. The cubemap pass
// skips the time-varying stars and the fbm Milky Way so ambient light and reflections stay clean.

uniform vec3 moon_dir = vec3(0.35, 0.6, -0.45);	// direction from the camera toward the moon
uniform float fill = 1.0;						// extra gain used only for the radiance cubemap so it lights the city

const vec3 ZENITH = vec3(0.004, 0.008, 0.024);
const vec3 HORIZON = vec3(0.025, 0.035, 0.075);
const vec3 GROUND = vec3(0.005, 0.006, 0.011);
const vec3 SODIUM = vec3(0.10, 0.055, 0.03);
const vec3 MOON_COLOR = vec3(0.92, 0.94, 1.0);
const float MOON_RADIUS = 0.014;
// normal to the great circle the Milky Way runs along: a diagonal band arching across the northern sky
const vec3 BAND_AXIS = vec3(0.7827, 0.5820, 0.2208);

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

vec3 hash33(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.xxy + p.yxx) * p.zyx);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm3(vec2 p) {
	float sum = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 3; i++) {
		sum += amp * noise(p);
		p = mat2(vec2(1.6, 1.2), vec2(-1.2, 1.6)) * p;
		amp *= 0.5;
	}
	return sum;
}

// One layer of stars on a grid of direction cells. A star can sit anywhere in the middle 40% of its cell,
// so its pin-point never crosses a cell boundary and no neighbour lookup is needed.
vec3 stars(vec3 dir, float scale, float prob, float radius, float gain) {
	vec3 cell = floor(dir * scale);
	vec3 h = hash33(cell);
	if (h.x > prob) {
		return vec3(0.0);
	}
	vec3 sdir = normalize(cell + 0.5 + 0.4 * (h.yzx - 0.5));
	vec3 h2 = hash33(cell + 71.7);
	// smooth falloff from the cell centre projected onto the sky, squared to stay a crisp pin-point
	float core = 1.0 - smoothstep(0.0, radius, length(dir - sdir));
	core *= core;
	// steep magnitude curve: mostly faint stars, a handful of bright ones
	float mag = gain * (0.18 + 0.82 * pow(h2.x, 3.0));
	// slow, shallow scintillation from two detuned sines so neighbouring stars never pulse together
	float tw = 1.0 + 0.3 * sin(TIME * (1.3 + 3.2 * h2.y) + h2.z * 37.0) * sin(TIME * (0.7 + 1.9 * h.z) + h2.x * 19.0);
	vec3 tint = mix(vec3(0.72, 0.82, 1.0), vec3(1.0, 0.86, 0.68), smoothstep(0.35, 0.95, h2.y));
	return tint * core * mag * tw;
}

// Faint great-circle band. The visible pass adds 3-octave clouds and a dark dust rift; the cubemap pass
// takes the smooth band alone so the radiance cube has no noisy texels.
vec3 milky_way(vec3 dir, bool cheap) {
	float b = dot(dir, BAND_AXIS);
	float band = exp(-pow(b * 4.4, 2.0));
	band *= smoothstep(0.03, 0.3, dir.y);
	const vec3 COOL = vec3(0.52, 0.62, 0.95);
	const vec3 WARM = vec3(0.95, 0.86, 0.74);
	vec3 tint = mix(COOL, WARM, 0.6);
	float clouds = 0.62 + 0.3 * dot(dir, vec3(0.35, 0.1, -0.93));
	if (!cheap) {
		// cheap stereographic-ish projection: continuous everywhere, no azimuth seam
		vec2 p = dir.xz / (dir.y + 1.4);
		float cloud = fbm3(p * 3.4 + vec2(3.1, 7.4));
		float rift = fbm3(p * 6.5 + vec2(11.2, 2.6));
		clouds = 0.3 + 1.05 * smoothstep(0.3, 0.7, cloud);
		clouds *= 1.0 - 0.65 * smoothstep(0.45, 0.68, rift) * smoothstep(0.1, 0.7, band);
		tint = mix(COOL, WARM, smoothstep(0.35, 0.7, cloud));
	}
	return tint * band * clouds * 0.027;
}

// Moon disc shaded like a gibbous moon from a fake local sun, plus a tight glow, a soft halo and a wide
// faint cool bloom. Peak disc radiance stays around 4.4-5.0 so bloom does not blow out.
vec3 moon(vec3 dir, vec3 m, vec3 right, vec3 upv) {
	float c = dot(dir, m);
	float cpos = max(c, 0.0);
	vec3 res = vec3(0.86, 0.92, 1.0) * (pow(cpos, 900.0) * 0.5 + pow(cpos, 2000.0) * 0.6);
	res += vec3(0.5, 0.64, 1.0) * pow(cpos, 80.0) * 0.05;
	vec3 off = dir - m * c;
	float ang = length(off);
	if (ang < MOON_RADIUS) {
		vec2 q = vec2(dot(off, right), dot(off, upv)) / MOON_RADIUS;
		float r2 = dot(q, q);
		vec3 n = vec3(q, sqrt(max(1.0 - r2, 0.0)));
		// fake sun sits up and to one side of the viewer: terminator falls asymmetrically on the far limb
		vec3 L = normalize(vec3(-0.55, 0.28, 0.79));
		float lam = max(dot(n, L), 0.0);
		float shade = smoothstep(0.0, 0.28, lam) * (0.42 + 0.58 * lam);
		float maria = mix(0.86, 1.0, smoothstep(0.38, 0.68, noise(q * 2.2 + vec2(3.7, 1.9)) * 0.65 + noise(q * 4.1 + vec2(8.3, 0.7)) * 0.35));
		float limb = 0.86 + 0.14 * sqrt(max(1.0 - r2, 0.0));
		float disc = 1.0 - smoothstep(MOON_RADIUS * 0.88, MOON_RADIUS, ang);
		vec3 surf = MOON_COLOR * 4.8 * shade * limb * maria;
		res = mix(res, surf, disc);
	}
	return res;
}

void sky() {
	vec3 dir = EYEDIR;
	vec3 m = normalize(moon_dir);
	float up = max(dir.y, 0.0);

	// 1. deep navy zenith giving way to a lighter blue-slate horizon
	vec3 col = mix(HORIZON, ZENITH, pow(up, 0.48));

	// 2. warm sodium light pollution hugging the horizon, stronger toward one side of the city
	float haze = pow(1.0 - up, 7.0);
	vec2 az = normalize(dir.xz + vec2(1e-4, 0.0));
	float side = 0.55 + 0.45 * (0.5 + 0.5 * dot(az, vec2(-0.8, 0.6)));
	col += SODIUM * haze * side;

	// 3. faint Milky Way band
	col += milky_way(dir, AT_CUBEMAP_PASS);

	// 4. pin-point stars, only in the visible pass (far too small to resolve in the cubemap) and thinned
	// out toward the horizon by atmospheric extinction
	if (!AT_CUBEMAP_PASS) {
		float vis = smoothstep(0.02, 0.25, dir.y);
		if (vis > 0.0) {
			vec3 st = stars(dir, 38.0, 0.14, 0.0010, 0.55);
			st += stars(dir, 64.0, 0.075, 0.0013, 0.8);
			st += stars(dir, 100.0, 0.035, 0.0017, 1.15);
			col += st * vis;
		}
	}

	// 5. moon disc and glow, hidden as it sinks under the skyline
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), m) + vec3(1e-4, 0.0, 0.0));
	vec3 upv = cross(m, right);
	col += moon(dir, m, right, upv) * smoothstep(-0.02, 0.03, dir.y);

	// 6. below the horizon fade to very dark ground
	col = mix(col, GROUND, 1.0 - smoothstep(-0.05, 0.0, dir.y));

	COLOR = col * (AT_CUBEMAP_PASS ? fill : 1.0);
}
