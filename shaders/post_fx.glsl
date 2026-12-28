#[compute]
#version 450
// Full-screen pass over the finished scene, before bloom and tone mapping: shadows of the drifting clouds,
// shafts of sunlight, heat shimmer, motion blur, rain streaks, lens flare and a light filmic grade.
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;

layout(rgba16f, set = 0, binding = 0) uniform image2D out_image;
layout(set = 0, binding = 1) uniform sampler2D source;
layout(set = 0, binding = 2) uniform sampler2D depth_map;
layout(set = 0, binding = 3) uniform sampler2D velocity_map;
layout(set = 0, binding = 4, std140) uniform Params {
	mat4 camera;          // view to world
	mat4 last_view;       // world to view, previous frame
	vec4 lens;            // projection x, projection y, near, far
	vec4 sun;             // direction to the sun, clock in seconds
	vec4 sun_screen;      // uv of the sun, strength of the shafts, cloud cover
	vec4 amounts;         // motion blur, heat haze, cloud shadow, sharpening
	vec4 sun_colour;
	vec4 size;            // pixels, 1 / pixels
	vec4 grade;           // vignette, unused, chromatic fringing, split-tone strength
	vec4 weather;         // rain streaks, lens flare, night, unused
} p;

const vec3 WIND = vec3(27.0, 0.0, 13.0);

float hash(vec2 q) {
	vec3 r = fract(vec3(q.xyx) * 0.1031);
	r += dot(r, r.yzx + 33.33);
	return fract((r.x + r.y) * r.z);
}

float noise(vec2 q) {
	vec2 i = floor(q);
	vec2 f = fract(q);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 q) {
	float sum = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 5; i++) {
		sum += amp * noise(q);
		q = mat2(vec2(1.6, 1.2), vec2(-1.2, 1.6)) * q;
		amp *= 0.5;
	}
	return sum;
}

// reverse-z depth to metres in front of the camera
float metres(float d) {
	return p.lens.z * p.lens.w / (p.lens.z + d * (p.lens.w - p.lens.z));
}

vec3 view_at(vec2 uv, float dist) {
	return vec3((uv.x * 2.0 - 1.0) / p.lens.x, (1.0 - uv.y * 2.0) / p.lens.y, -1.0) * dist;
}

// one layer of thin, slanted rain streaks falling across the screen
float rain_layer(vec2 uv, float t, float aspect, float cols, float speed, float seed) {
	vec2 q = vec2(uv.x * aspect * cols + uv.y * 2.1, uv.y * 6.0);
	q.y -= t * speed;
	vec2 cell = floor(q);
	vec2 f = fract(q);
	float rnd = hash(cell + seed * 31.7);
	float fx = 0.15 + 0.7 * hash(cell + 5.3 + seed);
	float cy = fract(f.y + hash(cell + 11.7 + seed) * 7.0);
	float len = 0.25 + 0.35 * hash(cell + 17.1 + seed);
	float track = smoothstep(0.075, 0.0, abs(f.x - fx));
	float body = smoothstep(0.0, len * 0.35, cy) * (1.0 - smoothstep(len * 0.55, len, cy));
	return track * body * step(0.6, rnd);
}

void main() {
	ivec2 pixel = ivec2(gl_GlobalInvocationID.xy);
	if (pixel.x >= int(p.size.x) || pixel.y >= int(p.size.y)) {
		return;
	}
	vec2 uv = (vec2(pixel) + 0.5) * p.size.zw;
	float raw = textureLod(depth_map, uv, 0.0).r;
	float dist = metres(raw);
	bool sky = raw <= 0.0;
	vec3 view = view_at(uv, dist);
	vec3 world = (p.camera * vec4(view, 1.0)).xyz;
	vec3 eye = p.camera[3].xyz;
	vec3 ray = normalize(world - eye);

	// heat shimmer: far down the street, just around eye level
	vec2 at = uv;
	float hot = p.amounts.y * smoothstep(30.0, 120.0, dist) * (sky ? 0.0 : 1.0) * smoothstep(0.035, 0.0, abs(ray.y + 0.012));
	if (hot > 0.001) {
		vec2 cell = vec2(uv.x * 90.0, uv.y * 160.0 + p.sun.w * 5.0);
		at += (vec2(noise(cell), noise(cell + 31.7)) - 0.5) * vec2(0.0022, 0.0035) * hot;
	}

	vec4 base = textureLod(source, at, 0.0);
	vec3 col = base.rgb;
	// chromatic fringing towards the corners of the lens (top tiers; the film overlay adds a little on all)
	if (p.grade.z > 0.0001) {
		vec2 from_middle = uv - 0.5;
		vec2 off = from_middle * dot(from_middle, from_middle) * p.grade.z * 0.0026;
		col.r = textureLod(source, at - off, 0.0).r;
		col.b = textureLod(source, at + off, 0.0).b;
	}

	// motion blur
	if (p.amounts.x > 0.0) {
		vec2 motion = textureLod(velocity_map, uv, 0.0).xy;
		if (motion.x <= -0.99 && motion.y <= -0.99) {
			// nothing moved here on its own, so only the camera did
			vec3 before = (p.last_view * vec4(sky ? eye + ray * 5000.0 : world, 1.0)).xyz;
			motion = vec2(0.0);
			if (before.z < -0.05) {
				vec2 ndc = vec2(before.x * p.lens.x, before.y * p.lens.y) / -before.z;
				motion = uv - vec2(ndc.x * 0.5 + 0.5, 0.5 - ndc.y * 0.5);
			}
		}
		motion *= p.amounts.x;
		float len = length(motion);
		if (len > 0.028) {
			motion *= 0.028 / len;
		}
		if (length(motion * p.size.xy) > 1.5) {
			float total = 1.0;
			float jitter = hash(vec2(pixel) + p.sun.w);
			for (int i = 0; i < 8; i++) {
				float k = (float(i) + jitter) / 8.0 - 0.5;
				vec2 tap = at + motion * k;
				// something much nearer than this pixel should not be smeared into it
				float w = metres(textureLod(depth_map, tap, 0.0).r) > dist * 0.7 ? 1.0 : 0.2;
				col += textureLod(source, tap, 0.0).rgb * w;
				total += w;
			}
			col /= total;
		}
	}

	// shadows of the clouds, sweeping over the ground at 30 m/s
	if (p.amounts.z > 0.0 && !sky && p.sun.y > 0.08) {
		vec3 q = world + p.sun.xyz * ((1200.0 - world.y) / p.sun.y) - WIND * p.sun.w;
		float shade = clamp((fbm(q.xz / 1500.0) - p.sun_screen.w - 0.015) * 7.0, 0.0, 1.0);
		col *= mix(vec3(1.0), vec3(0.68, 0.72, 0.82), shade * p.amounts.z * (1.0 - smoothstep(5000.0, 9000.0, dist)));
	}

	// shafts of light: march towards the sun and count how much open sky lies on the way
	if (p.sun_screen.z > 0.001) {
		const int TAPS = 40;
		vec2 stride = (p.sun_screen.xy - uv) / float(TAPS);
		float aspect = p.size.x / p.size.y;
		vec2 tap = uv + stride * hash(vec2(pixel) * 1.7);
		float light = 0.0;
		float weight = 1.0;
		for (int i = 0; i < TAPS; i++) {
			if (tap.x > 0.0 && tap.x < 1.0 && tap.y > 0.0 && tap.y < 1.0 && textureLod(depth_map, tap, 0.0).r <= 0.0) {
				float near_sun = smoothstep(0.55, 0.0, length((tap - p.sun_screen.xy) * vec2(aspect, 1.0)));
				light += weight * near_sun * near_sun;
			}
			weight *= 0.965;
			tap += stride;
		}
		col += p.sun_colour.rgb * light / float(TAPS) * p.sun_screen.z * (sky ? 0.35 : 1.0);
	}

	// lens flare: soft glare, an anamorphic streak and a few faint ghosts along the sun-centre line
	if (p.weather.y > 0.001 && p.sun_screen.z > 0.001) {
		float aspect = p.size.x / p.size.y;
		vec2 d = (uv - p.sun_screen.xy) * vec2(aspect, 1.0);
		float r = length(d);
		float core = exp(-r * r * 140.0) * 0.3 + exp(-r * 9.0) * 0.1;
		float streak = exp(-abs(d.y) * 130.0) * exp(-abs(d.x) * 3.2) * 0.28;
		vec3 glare = mix(p.sun_colour.rgb, vec3(1.0, 0.95, 0.85), 0.4);
		float vis = smoothstep(0.0, 0.5, p.sun_screen.z);
		col += glare * (core + streak) * p.weather.y * vis;
		vec2 axis = vec2(0.5) - p.sun_screen.xy;
		vec3 ghosts = vec3(0.0);
		for (int i = 1; i <= 3; i++) {
			float k = i == 1 ? 0.55 : (i == 2 ? 1.35 : 1.85);
			vec2 gp = p.sun_screen.xy + axis * k;
			float rad = 0.022 + 0.012 * float(i);
			float disc = smoothstep(rad, rad * 0.55, length((uv - gp) * vec2(aspect, 1.0)));
			vec3 gc = i == 1 ? vec3(1.0, 0.72, 0.42) : (i == 2 ? vec3(0.5, 0.8, 1.0) : vec3(0.8, 0.55, 1.0));
			ghosts += gc * disc * (0.06 - 0.012 * float(i));
		}
		col += ghosts * p.weather.y * vis;
	}

	// screen-space rain: two layers of streaks in front of the camera, paler by day and warmer at night
	if (p.weather.x > 0.001) {
		float aspect = p.size.x / p.size.y;
		float near_layer = rain_layer(uv, p.sun.w, aspect, 25.0, 6.2, 1.0);
		float far_layer = rain_layer(uv, p.sun.w, aspect, 13.0, 4.6, 2.5);
		vec3 tint = mix(vec3(0.6, 0.66, 0.76), vec3(0.92, 0.82, 0.68), p.weather.z);
		col += tint * (near_layer * 0.65 + far_layer * 1.2) * p.weather.x * 0.42;
	}

	// light sharpening and local contrast (high and ultra)
	if (p.amounts.w > 0.001) {
		vec2 px = p.size.zw;
		vec3 around = textureLod(source, at + vec2(px.x, 0.0), 0.0).rgb + textureLod(source, at - vec2(px.x, 0.0), 0.0).rgb
				+ textureLod(source, at + vec2(0.0, px.y), 0.0).rgb + textureLod(source, at - vec2(0.0, px.y), 0.0).rgb;
		col += clamp(col - around * 0.25, vec3(-0.16), vec3(0.16)) * 0.4 * p.amounts.w;
	}

	// cinematic split-tone (cool shadows, warm highlights) and a gentle lens vignette
	if (p.grade.w > 0.001) {
		float l = dot(col, vec3(0.2126, 0.7152, 0.0722));
		float lt = l / (1.0 + l);
		vec3 tint = mix(vec3(0.93, 0.985, 1.08), vec3(1.06, 1.0, 0.92), smoothstep(0.16, 0.62, lt));
		col = mix(col, col * tint, p.grade.w);
	}
	if (p.grade.x > 0.001) {
		vec2 c = (uv - 0.5) * vec2(mix(1.0, p.size.x / p.size.y, 0.35), 1.0);
		col *= 1.0 - p.grade.x * smoothstep(0.2, 0.85, dot(c, c));
	}

	imageStore(out_image, pixel, vec4(col, base.a));
}
