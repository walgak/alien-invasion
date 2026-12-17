shader_type canvas_item;
render_mode unshaded;

uniform float visual_time;
uniform float seed;
uniform float activity = 1.0;

float hash21(vec2 point) {
	vec3 p = fract(vec3(point.xyx) * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float vapor_noise(vec2 point) {
	vec2 cell = floor(point);
	vec2 f = fract(point);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(cell), hash21(cell + vec2(1, 0)), f.x),
		mix(hash21(cell + vec2(0, 1)), hash21(cell + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	float depth = UV.y;
	float x = UV.x * 2.0 - 1.0;
	float age = depth * 6.0 - visual_time * 2.0;
	float billow = vapor_noise(vec2(x * 2.7 + seed, age));
	float grain = vapor_noise(vec2(x * 7.2 + seed * 2.0, age * 2.7));
	float center = sin(depth * 7.8 + seed - visual_time * 0.70) * depth * 0.14;
	float width = 0.26 + smoothstep(0.03, 0.76, depth) * 0.53;
	float span = (x - center) / width;
	float cross_section = exp(-span * span * 2.7);
	float edge_fade = 1.0 - smoothstep(0.75, 1.0, abs(x));
	float drift = smoothstep(0.0, 0.11, depth) * (1.0 - smoothstep(0.23, 1.0, depth));
	float density = smoothstep(0.17, 0.84, billow * 0.76 + grain * 0.24);
	float alpha = cross_section * edge_fade * drift * (0.18 + 0.62 * density) * activity;
	vec3 water = mix(vec3(0.33, 0.50, 0.59), vec3(0.82, 0.91, 0.93), density);
	COLOR = vec4(water, alpha * COLOR.a);
}
