shader_type sky;

// A starry backdrop. The light the sky casts on the board (the cubemap pass)
// keeps the colours of the plain sky it replaces, so nothing changes shade.

// Without sin(), which loses precision and leaves seams between noise cells
float hash(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x),
			mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x),
			mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

float stars(vec3 dir, float scale, float share) {
	vec3 p = dir * scale;
	vec3 cell = floor(p);
	float h = hash(cell);
	if (h < 1.0 - share) {
		return 0.0;
	}
	float d = length(fract(p) - 0.5);
	return smoothstep(0.35, 0.0, d) * (0.4 + 0.6 * hash(cell + 7.0));
}

void sky() {
	if (AT_CUBEMAP_PASS) {
		// The plain sky's defaults, converted from sRGB
		vec3 horizon = pow(vec3(0.646, 0.656, 0.67), vec3(2.2));
		if (EYEDIR.y > 0.0) {
			COLOR = mix(horizon, pow(vec3(0.385, 0.454, 0.55), vec3(2.2)), sqrt(EYEDIR.y));
		} else {
			COLOR = mix(horizon, pow(vec3(0.2, 0.169, 0.133), vec3(2.2)), sqrt(sqrt(-EYEDIR.y)));
		}
	} else {
		float cloud = noise(EYEDIR * 3.0) * 0.65 + noise(EYEDIR * 9.0) * 0.35;
		vec3 color = mix(vec3(0.012, 0.014, 0.035), vec3(0.07, 0.035, 0.12), smoothstep(0.35, 0.85, cloud));
		color += vec3(0.9, 0.92, 1.0) * stars(EYEDIR, 130.0, 0.05);
		color += vec3(1.0, 0.85, 0.6) * stars(EYEDIR, 55.0, 0.025);
		COLOR = color;
	}
}
