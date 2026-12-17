shader_type canvas_item;
// Refract one complete sky texture: distant stars, nebulae, planets and moons.
// Optical lensing affects every layer; physical celestial tides stay separate.
// The matching controller in space_folds.gd must keep array capacities synchronized.
render_mode unshaded;

uniform sampler2D celestial_texture : repeat_disable, filter_linear;
uniform vec2 arena_size = vec2(540.0, 960.0);
uniform float camera_left = 0.0;
uniform float wind_pan = 0.0;
uniform int lens_count = 0;
uniform vec4 lenses[8]; // center, influence radius, strength
uniform vec4 lens_styles[8]; // core radius, direction, object flag, simulation time
uniform vec4 lens_colors[8]; // active well tint; zero alpha keeps the default fold palette
uniform float wave_distances[8]; // integrated 3x gravity travel, -1 for non-field effects
uniform float wave_length = 112.0;
uniform int strand_count = 0;
uniform vec4 strands[6]; // boss/tail endpoint, rock/cannon endpoint
uniform vec4 strand_styles[6]; // width, strength, simulation time, travel direction
uniform int tap_ripple_count = 0;
uniform vec4 tap_ripples[16]; // fixed ship origin, outward radius, lifetime strength
uniform float refraction_strength : hint_range(0.0, 1.0) = 1.0;
uniform float effect_glow : hint_range(0.0, 1.0) = 1.0;
uniform float edge_strength = 0.0;
uniform float edge_release = 0.0;
uniform float screen_corner_radius = 0.0;
uniform float visual_time = 0.0;
uniform float solar_activity = 0.45;

float wind_hash(vec2 p) { return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
// Smooth low-opacity gas replaces nearby particle tracers. It is sampled in
// the same displaced coordinates, so all the existing gravity bends remain.
// Opacity is one tenth of the former particle brightness at matching activity.
float wind_noise(vec2 p) {
	vec2 i=floor(p),f=fract(p); f=f*f*(3.0-2.0*f);
	return mix(mix(wind_hash(i),wind_hash(i+vec2(1,0)),f.x),mix(wind_hash(i+vec2(0,1)),wind_hash(i+vec2(1,1)),f.x),f.y);
}
vec4 solar_wind(vec2 pixel) {
	vec2 flow=pixel+vec2(sin(pixel.y*0.003+visual_time*0.11)*26.0,-visual_time*72.0);
	flow.x-=flow.y*0.18;
	vec2 p=flow/vec2(115.0,275.0);
	float broad=wind_noise(p);
	float curls=wind_noise(p*2.4+vec2(broad*1.7,visual_time*0.04));
	float billow=broad*0.62+curls*0.28+wind_noise(p*5.1+curls)*0.10;
	float cloud=smoothstep(0.30,0.78,billow);
	float brightness=cloud*solar_activity*(0.36+solar_activity*0.38)*0.10;
	vec3 tint=mix(vec3(0.13,0.40,0.63),vec3(0.64,0.85,0.94),curls);
	return vec4(tint*brightness,brightness);
}

void fragment() {
	// Sum a bounded set of well/rock lenses and tethers before sampling the sky once.
	// Final red/blue offset samples add subtle dispersion along the same displacement.
	vec2 screen = UV * arena_size;
	vec2 pixel = screen + vec2(camera_left,0.0);
	vec2 displacement = vec2(0.0);
	vec3 gleam = vec3(0.0);
	float shade = 0.0;
	float dispersion = 0.0;
	for (int i = 0; i < 8; i++) {
		if (i >= lens_count) { break; }
		vec4 lens = lenses[i];
		vec4 style = lens_styles[i];
		vec2 delta = pixel - lens.xy;
		// Ring lenses are thin, exaggerated gravity creases. Object and well
		// lenses retain their deeper throat distortion.
		bool ring_mode = style.z > 1.5;
		bool shield_mode = style.z > 2.5;
		bool death_mode = style.z > 3.5;
		bool object_mode = style.z > 0.5 && !ring_mode;
		float flatten = object_mode ? 1.0 : (ring_mode ? 0.94 : 0.83);
		vec2 surface = delta / vec2(1.0, flatten);
		float radius = length(surface);
		if (radius >= lens.z || radius < 0.5) { continue; }
		vec2 normal = surface / radius;
		float shell = max(radius - style.x, 0.0);
		float ring_distance = abs(radius - style.x);
		float ring_width = death_mode ? 60.0 : (shield_mode ? 28.0 : 24.0);
		float ring_envelope = exp(-ring_distance * ring_distance / (ring_width * ring_width));
		float envelope = ring_mode ? ring_envelope : (1.0 - smoothstep(lens.z * 0.66, lens.z, radius)) * smoothstep(style.x * 0.65, style.x + 9.0, radius);
		float phase = shell * 0.255 - style.w * style.y * 5.5;
		bool lake_wave = wave_distances[i] >= 0.0 && !ring_mode && !object_mode;
		// True circular crests cross the full screen. Their measured phase comes
		// from the same force calculation as ship movement, including acceleration.
		// White crests move to larger radii; black crests converge on the horizon.
		float circular_radius = length(delta);
		float lake_fade = pow(1.0 + max(circular_radius - style.x, 0.0) / 155.0, -1.15);
		lake_fade *= smoothstep(style.x * 0.85, style.x + 16.0, circular_radius);
		if (lake_wave) {
			phase = (circular_radius - style.x - style.y * wave_distances[i]) * TAU / wave_length;
			envelope = lake_fade;
		}
		float wave = sin(phase);
		float ripple = wave * envelope;
		float throat = ring_mode ? ring_envelope : exp(-shell * shell / (object_mode ? 620.0 : 1750.0));
		float bend = ring_mode ? (ring_envelope * clamp((radius - style.x) / ring_width, -1.0, 1.0) * (shield_mode ? 5.0 : 10.0) * lens.w * (1.0 + 0.12 * sin(style.w * 3.0))) : (ripple * (object_mode ? 3.0 : 9.0) + throat * (object_mode ? 15.0 : 27.0) * -style.y) * lens.w;
		// Retain the deep elliptical throat locally, then add the circular wave
		// separately so its shape and speed do not inherit the spiral's rotation.
		if (lake_wave) { bend = throat * 27.0 * -style.y * lens.w; }
		// Living shields retain moving pressure ripples inside and beyond their
		// glass shell. These are displaced samples, never opaque circular lines.
		if (shield_mode && !death_mode) {
			float soft_mask = (1.0 - smoothstep(lens.z * 0.62, lens.z, radius)) * smoothstep(8.0, 24.0, radius);
			float wave_phase = (radius - style.x) * 0.16 - style.w * 5.2;
			float moving_waves = sin(wave_phase) * 0.70 + sin(wave_phase * 0.53 + 1.4) * 0.30;
			bend = (ring_envelope * clamp((radius - style.x) / ring_width, -1.0, 1.0) * 2.1 + moving_waves * soft_mask * 1.75) * lens.w;
		}
		// One broad pressure front avoids tightly aliased concentric creases at
		// death-wave strength. It stretches and compresses a wide band of sky.
		if (death_mode) { bend = -ring_envelope * clamp((radius - style.x) / 60.0, -1.0, 1.0) * 4.0 * lens.w; }
		vec2 tangent = vec2(-normal.y, normal.x);
		// A smooth spiral throat carries the sky around the event horizon as well
		// as into/out of it. Integer angular harmonics keep the atan seam invisible.
		float swirl = 1.0;
		if (!ring_mode && !object_mode) {
			float angle = atan(surface.y, surface.x);
			swirl = style.y * (1.0 + 0.16 * sin(angle * 2.0 + shell * 0.06 - style.w * 0.7));
		}
		vec2 lens_displacement = (normal * bend + tangent * throat * (death_mode ? 0.0 : (ring_mode ? 2.0 : (object_mode ? 0.0 : 6.0))) * swirl * lens.w) * vec2(1.0, flatten);
		if (lake_wave) {
			// A smooth ridge and a shallower trough read as displaced water instead
			// of drawn rings. No particles or geometry scale with screen coverage.
			float lake_profile = sin(phase) + 0.22 * sin(phase * 2.0);
			lens_displacement += delta / max(circular_radius, 0.5) * lake_profile * lake_fade * 13.0 * lens.w;
		}
		displacement += lens_displacement;
		// Opposing light and shadow on each fold give its refracted ridge thickness.
		float crest = pow(max(0.0, cos(phase)), lake_wave ? 3.0 : 12.0) * envelope;
		float trough = pow(max(0.0, -cos(phase + 0.55)), lake_wave ? 3.0 : 6.0) * envelope;
		float rim_distance = (radius - style.x - 6.0) / 5.0;
		float rim = exp(-rim_distance * rim_distance);
		float lighting = 0.4 + 0.6 * max(dot(normal, normalize(vec2(-0.5, -0.8))), 0.0);
		vec3 tint = style.y < 0.0 && !object_mode ? vec3(0.52, 0.40, 1.0) : vec3(0.40, 0.84, 1.0);
		tint = mix(tint, lens_colors[i].rgb, lens_colors[i].a);
		gleam += shield_mode ? vec3(0.0) : tint * (ring_mode ? ring_envelope * 0.06 : (crest * 0.105 * lighting + rim * 0.2)) * lens.w;
		shade += (ring_mode ? throat * 0.008 : (trough * 0.2 + throat * 0.15)) * lens.w;
		dispersion += (ring_mode ? ring_envelope * (shield_mode ? 0.012 : 0.1) : (crest + rim) * 0.20) * lens.w;
	}
	// One localized ridge per press, never an oscillating held-finger field.
	// These share the existing sky samples and stay independent of well slots.
	for (int i = 0; i < 16; i++) {
		if (i >= tap_ripple_count) { break; }
		vec4 front = tap_ripples[i];
		vec2 delta = pixel-front.xy;
		float radius = length(delta);
		float distance_to_front = radius-front.z;
		if (front.w <= 0.0 || radius<0.5 || abs(distance_to_front)>42.0) { continue; }
		vec2 normal = delta/radius;
		float profile = distance_to_front/14.0;
		float ridge = exp(-profile*profile);
		displacement -= normal*profile*ridge*11.0*front.w;
		float light = exp(-pow((distance_to_front+4.0)/5.0,2.0));
		float dark = exp(-pow((distance_to_front-5.0)/8.0,2.0));
		gleam += vec3(0.25,0.66,1.0)*light*0.035*front.w;
		shade += dark*0.12*front.w;
		dispersion += ridge*0.08*front.w;
	}
	for (int i = 0; i < 6; i++) {
		if (i >= strand_count) { break; }
		vec4 strand = strands[i];
		vec4 style = strand_styles[i];
		vec2 axis = strand.zw - strand.xy;
		float length_squared = max(dot(axis, axis), 1.0);
		float along = clamp(dot(pixel - strand.xy, axis) / length_squared, 0.0, 1.0);
		vec2 tangent = axis * inversesqrt(length_squared);
		vec2 normal = vec2(-tangent.y, tangent.x);
		float bend = sin(along * TAU * 2.0 + style.z * 4.0) * 3.0 * sin(along * 3.14159265);
		vec2 nearest = strand.xy + axis * along + normal * bend;
		vec2 delta = pixel - nearest;
		float distance_to_strand = length(delta);
		if (distance_to_strand > style.x * 2.8) { continue; }
		float cross_section = dot(delta, normal) / style.x;
		float envelope = exp(-distance_to_strand * distance_to_strand / (style.x * style.x));
		float travel = sin(along * 24.0 - style.z * style.w * 12.0);
		// A cylindrical lens stretches the sky across the strand, with travelling folds.
		displacement += normal * cross_section * envelope * 22.0 * style.y;
		displacement += tangent * travel * envelope * 5.0 * style.y;
		float highlight_distance = (cross_section + 0.38) * 3.8;
		float shadow_distance = (cross_section - 0.5) * 2.8;
		float highlight = exp(-highlight_distance * highlight_distance);
		float shadow = exp(-shadow_distance * shadow_distance);
		float ends = smoothstep(0.0, 0.06, along) * (1.0 - smoothstep(0.94, 1.0, along));
		gleam += vec3(0.33, 0.70, 0.9) * highlight * envelope * ends * style.y * 0.085;
		shade += shadow * envelope * ends * style.y * 0.22;
		dispersion += envelope * style.y * 0.3;
	}
	// A rounded-rectangle optical bubble follows the display's shape. Its broad
	// refraction replaces painted boundary lines; release discharges the same
	// edge field with light whenever any white hole expires or annihilates.
	if (edge_strength > 0.0 || edge_release > 0.0) {
		vec2 centered = screen - arena_size * 0.5;
		vec2 q = abs(centered) - (arena_size * 0.5 - vec2(7.0 + screen_corner_radius));
		vec2 outside = max(q, vec2(0.0));
		float distance_inside = -(length(outside) + min(max(q.x, q.y), 0.0) - screen_corner_radius);
		vec2 normal = q.x > q.y ? vec2(sign(centered.x), 0.0) : vec2(0.0, sign(centered.y));
		if (length(outside) > 0.01) { normal = normalize(outside) * sign(centered); }
		float envelope = exp(-pow((distance_inside - 5.0) / 11.3333, 2.0));
		float release_envelope = exp(-pow((distance_inside - (1.0 - edge_release) * 33.3333) / 15.0, 2.0));
		float wave = sin(distance_inside * 0.09 - visual_time * 4.0);
		displacement += normal * (wave * 38.0 + 35.0) * envelope * edge_strength;
		displacement += normal * release_envelope * 75.0 * edge_release;
		gleam += vec3(0.45, 0.85, 1.0) * (envelope * 0.07 * edge_strength + release_envelope * pow(edge_release, 3.0) * 0.65);
		dispersion += envelope * edge_strength + release_envelope * edge_release;
	}
	// All sky layers share the same optical mapping. The previous tiny distant
	// multiplier and separate star canvas suppressed the very ripples we need
	// for readable gravity. Logical coordinates keep the effect phone-independent.
	vec2 half_pixel = vec2(0.5)/arena_size;
	vec2 warp=displacement/arena_size*refraction_strength;
	vec2 warped_uv=clamp(UV+warp,half_pixel,vec2(1.0)-half_pixel);
	vec4 sky=texture(celestial_texture,warped_uv);
	// Subpixel chromatic separation gives the refracted ridges a liquid edge
	// without blur. Its fixed two extra samples cost the same for every lens.
	vec2 fringe=normalize(displacement+vec2(0.0001))*min(dispersion,0.65)*refraction_strength/arena_size;
	sky.r=texture(celestial_texture,clamp(warped_uv+fringe,half_pixel,vec2(1.0)-half_pixel)).r;
	sky.b=texture(celestial_texture,clamp(warped_uv-fringe,half_pixel,vec2(1.0)-half_pixel)).b;
	vec4 wind=solar_wind(warped_uv*arena_size+vec2(wind_pan,0.0));
	vec3 color=sky.rgb*(1.0-min(shade*0.08,0.12))+wind.rgb+gleam*effect_glow;
	COLOR=vec4(color,1.0);
}
