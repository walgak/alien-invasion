shader_type canvas_item;
render_mode unshaded;

// The frozen 3D boss render is fractured into a fixed mesh. Armor moves
// continuously while the authored energy flows between its reference stages.
uniform sampler2D sheet_texture : filter_linear, repeat_disable;
uniform bool model_snapshot = false;
uniform float source_frame_size = 320.0;
uniform vec4 frame_a = vec4(0.5, 110.0, 316.5, 610.0);
uniform vec2 pivot_a = vec2(167.0,350.0);
uniform vec2 pixels_per_unit = vec2(1.0);
// Only the luminous channels are used: the actual damaged 3D hull supplies
// armor, while the original paintings supply their distinctive plasma/fire.
uniform sampler2D reference_texture : filter_linear, repeat_disable;
uniform vec4 reference_frames[8];
uniform vec2 reference_pivots[8];
uniform float opacity = 1.0;
uniform float effect_time = 0.0;
uniform int boss_kind = 0;
uniform bool comet_palette = false;
uniform bool capital_palette = false;
uniform float light_strength = 1.0;
const vec2 SHEET_SIZE = vec2(2172.0, 724.0);
const float QUAD_SIZE = 360.0;
varying float primitive;
varying float seed;
varying float life;
varying vec2 energy_position;

vec2 rotate_point(vec2 point, float angle) {
	float c = cos(angle);
	float s = sin(angle);
	return vec2(point.x*c - point.y*s, point.x*s + point.y*c);
}

void vertex() {
	primitive = COLOR.a;
	seed = COLOR.b;
	life = 1.0;
	energy_position = VERTEX;
	if (primitive > 0.25) {
		vec2 center = (COLOR.rg - vec2(0.5)) * QUAD_SIZE;
		vec2 direction = normalize(center + vec2(0.0001));
		float delay = 0.14 + seed * 0.12;
		float t = max(effect_time - delay, 0.0);
		// Smooth onset with no hold or velocity jump at the release time.
		float travel_time = t - 0.065 * (1.0 - exp(-t / 0.065));
		vec2 at;
		float spin;
		float piece_scale;
		if (boss_kind == 0) {
			float fall = clamp(travel_time / 0.99, 0.0, 1.0);
			// The reference first tears the shell outward, then winds its
			// jagged pieces into a shrinking violet whirlpool.
			float tear = sin(clamp(fall / 0.30, 0.0, 1.0) * 3.141593) * 0.13;
			float radius_scale = 1.0 + tear - fall*fall;
			at = rotate_point(center, 5.4 * fall*fall + seed * fall * 0.65) * radius_scale;
			spin = fall * (2.5 + seed*3.5);
			piece_scale = max(0.015, radius_scale * (1.0 - fall*0.6));
			life = 1.0 - smoothstep(0.86,1.02,travel_time);
		} else {
			float speed = (boss_kind == 1 ? 150.0 : 110.0) + seed * 125.0;
			vec2 tangent = vec2(-direction.y, direction.x);
			at = center + (direction * speed + tangent * (seed-0.5) * 78.0) * travel_time;
			if (boss_kind == 2) at.y += travel_time*travel_time * 42.0;
			spin = travel_time * (seed-0.5) * 5.6;
			piece_scale = 1.0 - smoothstep(0.0,1.6,travel_time) * (boss_kind == 2 ? 0.34 : 0.52);
			life = 1.0 - smoothstep(0.68+seed*0.12,1.40,travel_time);
		}
		if (primitive > 0.75) {
			vec2 local = VERTEX - center;
			// A tumbling plate turns edge-on and back, keeping its source
			// paint and silhouette instead of becoming a flat confetti tile.
			local.x *= cos(travel_time * (1.8 + seed * 3.2));
			VERTEX = at + rotate_point(local, spin) * piece_scale;
		} else {
			// Sparks follow the same continuous flow as the armor; elongated
			// quads give the eye a readable motion trail between display frames.
			float spark_length = 3.0 + seed * 9.0;
			vec2 local = vec2(VERTEX.x * (0.7 + seed), VERTEX.y * spark_length);
			VERTEX = at + rotate_point(local, atan(direction.y,direction.x) - 1.570796);
			life *= smoothstep(0.05,0.20,effect_time) * (1.0 - smoothstep(0.85,1.4,effect_time));
		}
	}
	COLOR = vec4(1.0);
}

vec4 extract_frame(vec2 offset) {
	if (model_snapshot) {
		vec2 uv = vec2(0.5) + offset / source_frame_size;
		float inside = step(0.0,uv.x)*step(uv.x,1.0)*step(0.0,uv.y)*step(uv.y,1.0);
		return texture(sheet_texture, clamp(uv,vec2(0.0),vec2(1.0))) * inside;
	}
	vec2 pixel = pivot_a + offset * pixels_per_unit;
	vec2 inset = min(pixel - frame_a.xy, frame_a.zw - pixel);
	float inside = smoothstep(0.0, 26.0, min(inset.x, inset.y));
	vec2 framed = (pixel - (frame_a.xy + frame_a.zw) * 0.5) / ((frame_a.zw - frame_a.xy) * 0.5);
	inside *= 1.0 - smoothstep(0.78, 1.06, length(framed));
	vec3 rgb = texture(sheet_texture, clamp(pixel, frame_a.xy, frame_a.zw) / SHEET_SIZE).rgb;
	float light = max(max(rgb.r, rgb.g), rgb.b);
	float alpha = smoothstep(0.008, 0.10, light) * inside;
	return vec4(rgb * inside, alpha);
}

vec3 reference_energy(vec2 offset, int index, float fractional_motion) {
	// Advance the two neighboring reference images toward the interpolated
	// time as they blend. This preserves flow between their painted stages
	// rather than displaying eight held poses or duplicate complete hulls.
	vec2 sample_offset = offset;
	if (boss_kind == 0) {
		sample_offset = rotate_point(sample_offset, -fractional_motion * 0.24);
		sample_offset *= 1.0 + fractional_motion * 0.10;
	} else {
		sample_offset /= 1.0 + fractional_motion * 0.15;
	}
	vec4 bounds = reference_frames[index];
	vec2 pixel = reference_pivots[index] + sample_offset * pixels_per_unit;
	vec2 inset = min(pixel - bounds.xy, bounds.zw - pixel);
	float inside = smoothstep(0.0, 13.0, min(inset.x, inset.y));
	// Explosion tails overlap neighboring cells in the supplied strips. A
	// broad elliptical fade avoids displaying their rectangular crop edges.
	vec2 framed = (pixel - (bounds.xy + bounds.zw) * 0.5) / ((bounds.zw - bounds.xy) * 0.5);
	inside *= 1.0 - smoothstep(0.66, 1.03, length(framed));
	vec3 painted = texture(reference_texture, clamp(pixel, bounds.xy, bounds.zw) / SHEET_SIZE).rgb;
	float brightest = max(max(painted.r,painted.g),painted.b);
	float darkest = min(min(painted.r,painted.g),painted.b);
	float saturation = (brightest-darkest)/max(brightest,0.001);
	// Keep violet arcs, amber flame and blue electric rays, discarding
	// neutral metallic panels. Only the central reactor retains white fire.
	float luminous = smoothstep(0.16,0.48,saturation);
	float central_white = (1.0-smoothstep(18.0,58.0,length(offset))) * smoothstep(0.60,0.98,brightest);
	luminous = max(luminous,central_white);
	// Early reference frames still contain a complete hull. Limit their
	// emissive accents to the reactor so no second unbroken ship appears
	// behind the pieces that are physically leaving the original 3D body.
	float reactor_only = 1.0-smoothstep(66.0,104.0,length(offset));
	luminous *= mix(reactor_only,1.0,smoothstep(2.0,5.0,float(index)));
	float edge_fade = 1.0-smoothstep(250.0,305.0,length(offset));
	return painted * luminous * inside * edge_fade;
}

void fragment() {
	vec3 tint = boss_kind == 0 ? vec3(0.59,0.10,1.0) : (boss_kind == 1 ? vec3(0.54,0.89,1.0) : vec3(1.0,0.24,0.035));
	if (comet_palette) tint = vec3(0.22,0.82,1.0);
	if (capital_palette) tint = vec3(1.0,0.34,0.075);
	if (primitive > 0.75) {
		vec4 art = extract_frame((UV - vec2(0.5)) * QUAD_SIZE);
		float heat = smoothstep(0.03,0.2,effect_time) * (1.0-smoothstep(0.3,0.9,effect_time));
		art.rgb += tint * art.a * heat * 0.12 * light_strength;
		COLOR = vec4(model_snapshot ? art.rgb : art.rgb / max(art.a,0.001), art.a * opacity * life);
	} else if (primitive > 0.25) {
		vec2 q = (UV-vec2(0.5))*2.0;
		float alpha = exp(-q.x*q.x*3.5) * (1.0-smoothstep(0.35,1.0,abs(q.y)));
		COLOR = vec4(mix(tint,vec3(1.0),0.68),alpha*opacity*life*0.8*light_strength);
	} else {
		float radius = length(energy_position);
		float t = effect_time;
		float pulse = smoothstep(0.015,0.14,t) * exp(-max(t-0.14,0.0)*4.6);
		float core = exp(-radius*radius / (180.0 + 1400.0*t));
		float energy;
		float horizon = 0.0;
		if (boss_kind == 0) {
			float angle = atan(energy_position.y,energy_position.x);
			float core_radius = 27.0 * (1.0-smoothstep(0.2,0.65,t));
			horizon = (1.0-smoothstep(max(0.0,core_radius-1.0),max(0.001,core_radius),radius)) * step(0.1,core_radius);
			float collapse = 1.0 - smoothstep(0.12,1.16,t);
			float ring_at = 16.0 + 85.0*collapse;
			float band = (radius-ring_at)/(11.0+16.0*collapse);
			float arms = pow(0.5+0.5*cos(angle*3.0 + radius*0.06 + t*10.0),3.0);
			energy = exp(-band*band) * (0.10+arms*0.32) * smoothstep(0.02,0.22,t) * (1.0-smoothstep(0.64,1.3,t));
			energy += core*pulse*0.35;
		} else {
			float ring_at = 16.0 + 260.0 * max(t-0.06,0.0);
			float band = (radius-ring_at)/(4.0+12.0*t);
			float ring = exp(-band*band) * pulse * (boss_kind == 1 ? 0.55 : 0.24);
			energy = core*pulse*1.3 + ring;
		}
		energy *= 1.0-smoothstep(270.0,307.0,radius);
		vec3 light_color = mix(tint,vec3(1.0),clamp(core*pulse,0.0,0.9));
		float reference_age = clamp(t / 1.32,0.0,1.0) * 7.0;
		int lower = min(int(floor(reference_age)),6);
		float blend = reference_age-float(lower);
		vec3 authored = vec3(0.0);
		if (!capital_palette) {
			authored = mix(reference_energy(energy_position,lower,blend),
				reference_energy(energy_position,lower+1,blend-1.0),smoothstep(0.0,1.0,blend));
		}
		authored *= smoothstep(0.015,0.14,t);
		if (comet_palette) authored = tint*max(max(authored.r,authored.g),authored.b);
		vec3 radiance = (authored * 1.18 + light_color * energy * 0.55) * light_strength;
		float glow = clamp(max(max(radiance.r,radiance.g),radiance.b),0.0,0.96);
		float alpha = max(glow,horizon);
		COLOR = vec4(radiance / max(alpha,0.001) * (1.0-horizon),alpha*opacity);
	}
}
