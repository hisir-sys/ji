#[compute]
#version 450
// Full-screen pass over the finished scene, before bloom and tone mapping: shadows of the drifting clouds,
// shafts of sunlight, heat shimmer above hot streets and motion blur from the velocity buffer.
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
	vec4 amounts;         // motion blur, heat haze, cloud shadow, unused
	vec4 sun_colour;
	vec4 size;            // pixels, 1 / pixels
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

	imageStore(out_image, pixel, vec4(col, base.a));
}
