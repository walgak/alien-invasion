shader_type canvas_item;
// Separate transparent gas and planet passes leave nearer scenery between them.
// All passes still compose into one sky texture before gravity refraction.
// Coordinates are logical viewport pixels; visual_time is frozen by the pause menu.
render_mode unshaded;

uniform bool render_clouds = true;
uniform bool render_planets = true;
uniform sampler2D ocean_world : source_color, filter_linear_mipmap, repeat_enable;
uniform vec2 arena_size = vec2(540.0, 960.0);
uniform float visual_time = 0.0;
uniform float planet_time = 0.0;
uniform float planet_visibility = 1.0;
uniform vec3 sector_light = vec3(-0.4, -0.3, 0.8);
uniform vec3 world_light = vec3(-0.60, -0.72, 0.85);
uniform vec3 sector_grade = vec3(1.0);
uniform float light_period = 0.0;
uniform vec2 camera_jitter = vec2(0.0);
uniform float camera_pan = 0.0;
uniform int field_count = 0;
uniform vec4 gravity_fields[4]; // centre, outward/inward sign, visual scale

varying vec2 canvas_position;

float hash21(vec2 p) {
	// Integer mixing gives shared noise corners identical values on mobile GPUs.
	// Quantize fractional seeds once; all subsequent mixing is exact uint math.
	uvec2 cell = uvec2(ivec2(round(p * 1024.0)));
	uint value = cell.x * 1597334677u ^ cell.y * 3812015801u;
	value = (value ^ (value >> 16u)) * 2146121005u;
	value = (value ^ (value >> 15u)) * 2221713035u;
	value = value ^ (value >> 16u);
	return float(value & 16777215u) / 16777216.0;
}

float noise(vec2 p) {
	// Interpolate four hashed grid corners to avoid hard square boundaries.
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(cell), hash21(cell + vec2(1.0, 0.0)), f.x),
		mix(hash21(cell + vec2(0.0, 1.0)), hash21(cell + vec2(1.0)), f.x), f.y);
}

float cloud_noise(vec2 p) {
	// Three rotated noise octaves resolve the lit banks at a bounded mobile cost.
	float value = 0.0;
	float amplitude = 0.53;
	for (int octave = 0; octave < 3; octave++) {
		value += amplitude * noise(p);
		p = mat2(vec2(1.60, 1.20), vec2(-1.20, 1.60)) * p + vec2(8.3, 2.7);
		amplitude *= 0.48;
	}
	return value;
}

// Continuous noise in spherical object coordinates avoids the grid-like
// longitude patches that made large planets read as painted flat disks.
float hash31(vec3 p) {
	return hash21(p.xy + p.z * vec2(47.0, 113.0));
}
float noise3(vec3 p) {
	vec3 i = floor(p), f = fract(p);
	f = f*f*f*(f*(f*6.0-15.0)+10.0);
	float lower = mix(mix(hash31(i),hash31(i+vec3(1,0,0)),f.x),
		mix(hash31(i+vec3(0,1,0)),hash31(i+vec3(1,1,0)),f.x),f.y);
	float upper = mix(mix(hash31(i+vec3(0,0,1)),hash31(i+vec3(1,0,1)),f.x),
		mix(hash31(i+vec3(0,1,1)),hash31(i+vec3(1,1,1)),f.x),f.y);
	return mix(lower,upper,f.z);
}
float terrain(vec3 p) {
	return noise3(p)*0.54 + noise3(p*2.07+vec3(17.3,5.8,9.1))*0.28
		+ noise3(p*4.13+vec3(8.7,31.2,2.0))*0.13;
}

void vertex() {
	// Preserve logical pixel coordinates for the fragment shader.
	canvas_position = VERTEX;
}

// Distant bodies feel only a tiny optical tide, never foreground gameplay pull.
// The bounded sum vanishes when a hole closes; their normal travel continues.
vec2 tidal_force(vec2 at) {
	// The body and gas samples include parallax; field centres already use screen coordinates.
	at.x -= camera_pan;
	vec2 force=vec2(0.0);
	for (int i=0;i<4;i++) {
		if (i>=field_count) { break; }
		vec2 delta=gravity_fields[i].xy-at;
		float d=length(delta);
		force+=delta/max(d,1.0)*(-gravity_fields[i].z)*exp(-d/440.0)*min(gravity_fields[i].w,2.0);
	}
	return force;
}

#include "res://shaders/planet_presentation.gdshaderinc"

void fragment() {
	// Premultiplied compositing below preserves transparent gaps between gas and
	// opaque bodies. The final divide provides ordinary straight-alpha output.
	vec2 screen = canvas_position + camera_jitter;
	vec2 p = screen + vec2(camera_pan,0.0);
	vec2 uv = p / max(arena_size, vec2(1.0));
	vec3 color = vec3(0.0);
	float opacity = 0.0;
	if (render_clouds) {
// Broad shadow banks frame much finer lit wisps. The gas is deliberately
		// low contrast: its job is depth and motion, leaving targets in front.
		vec2 sky = (p-tidal_force(p)*1.2-vec2(0.0,visual_time*5.0))/410.0;
		float broad = cloud_noise(sky*1.1+vec2(6.2,3.8));
		vec2 eddy = vec2(broad,noise(sky*1.27+vec2(17.2,8.3)))-0.5;
		float cloud = cloud_noise(sky*3.8+eddy*1.6);
		float filament = noise(sky*vec2(7.6,12.8)+eddy*2.2);
		float band_distance = (uv.x-0.79+0.27*sin(uv.y*3.8+0.5))*1.8;
		float band = exp(-band_distance*band_distance*1.5);
		float density = smoothstep(0.27,0.76,cloud)*band;
		float rim = smoothstep(0.46,0.76,filament)*density;
		float shadows = smoothstep(0.31,0.61,broad);
		opacity = clamp(density*0.44+rim*0.06,0.0,0.48);
		float region = 0.5+0.5*sin(sky.x*0.53-sky.y*0.34+broad*2.8);
		vec3 gas = mix(vec3(0.014,0.031,0.052),vec3(0.027,0.074,0.093),region);
		gas = mix(gas,vec3(0.066,0.041,0.074),smoothstep(0.62,0.94,region)*0.52);
		gas *= 0.65+shadows*0.50;
		gas += vec3(0.035,0.063,0.075)*rim*0.72;
		color = gas*sector_grade*opacity;

	}

	if (render_planets && planet_visibility > 0.0) {
		float travel_span = arena_size.y + 2200.0;
		float travel = planet_time * 22.0 + arena_size.y * 0.40 + 300.0;
		vec3 world_color = vec3(0.0);
		float world_opacity = 0.0;
		paint_world(p,travel,travel_span,world_color,world_opacity);
		float backdrop = 1.0 - planet_visibility * world_opacity;
		color = color * backdrop + world_color * planet_visibility;
		opacity = opacity * backdrop + world_opacity * planet_visibility;
	}

	float vignette = 1.0-0.24*smoothstep(0.24,0.78,length(screen/max(arena_size,vec2(1.0))-vec2(0.5)));
	COLOR = vec4(color * vignette / max(opacity,0.001),opacity);
}
