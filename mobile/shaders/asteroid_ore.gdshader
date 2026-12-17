shader_type canvas_item;
render_mode unshaded;

uniform sampler2D ore_atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform vec2 ore_tile;
uniform bool volatile_ice = false;
uniform float seed = 0.0;
uniform float visual_time = 0.0;
uniform float tumble = 0.0;
uniform float hit_flash = 0.0;
uniform float damage = 0.0;
uniform float fresh_break = 0.0;
uniform vec2 travel_direction = vec2(0.0, 0.0);
uniform bool returned = false;

float hash21(vec2 point) {
	vec3 p = fract(vec3(point.xyx) * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float grit(vec2 point) {
	vec2 cell = floor(point);
	vec2 f = fract(point);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(cell), hash21(cell + vec2(1, 0)), f.x),
		mix(hash21(cell + vec2(0, 1)), hash21(cell + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	// Per-face normals and the cut mark ride in the mesh's color channels.
	// The same ore coordinates continue across both fracture generations.
	vec4 face = COLOR;
	vec2 xy = face.rg * 2.0 - 1.0;
	vec3 normal = normalize(vec3(xy, sqrt(max(0.025, 1.0 - dot(xy, xy)))));
	vec2 light_xy = vec2(-0.60 * cos(tumble) - 0.72 * sin(tumble), 0.60 * sin(tumble) - 0.72 * cos(tumble));
	vec3 key = normalize(vec3(light_xy, 0.85));
	float diffuse = max(0.0, dot(key, normal));
	vec3 halfway = normalize(key + vec3(0, 0, 1));
	float fleck = grit(UV * 38.0 + seed);
	float grain = grit(UV * 10.0 + seed * 1.9);
	float cuts = face.b;
	float color_alpha = face.a;
	vec3 material_color;

	if (volatile_ice) {
		// Blue interior, frost caught on the raised faces, clear cut edges.
		float cloud = grit(UV * 4.3 + seed * 0.8);
		float vein_phase = UV.x * 2.6 - UV.y * 1.5 + cloud * 0.72 + grain * 0.15;
		float veins = 1.0 - smoothstep(0.018, 0.095, abs(fract(vein_phase) - 0.5));
		float frost = smoothstep(0.25, 0.86, cloud * 0.83 + grain * 0.13 + fleck * 0.04);
		float rim = pow(1.0 - normal.z, 2.2);
		float gloss = pow(max(0.0, dot(normal, halfway)), 24.0);
		material_color = mix(vec3(0.075, 0.24, 0.35), vec3(0.72, 0.84, 0.89), frost);
		material_color *= 0.59 + 0.52 * diffuse;
		material_color += vec3(0.32, 0.43, 0.48) * (veins * 0.34 + gloss * 0.81 + rim * 0.40);
		material_color = mix(material_color, vec3(0.47, 0.75, 0.84) * (0.52 + diffuse * 0.48 + fleck * 0.30), cuts * 0.76);
		color_alpha *= 0.83 + frost * 0.15 + rim * 0.02;
	} else {
		// Use the original mineral detail as a repeatable surface, without
		// using its green-backed, circular edge as the new silhouette.
		vec2 texel = (ore_tile + vec2(0.5) + UV * 0.25) / vec2(3.0, 2.0);
		vec3 sample_color = texture(ore_atlas, texel).rgb;
		float value = dot(sample_color, vec3(0.25, 0.50, 0.25));
		float ember = smoothstep(0.16, 0.57, sample_color.r - max(sample_color.b, sample_color.g * 0.72));
		vec3 stone = vec3(0.43, 0.43, 0.44);
		if (ore_tile.y > 0.5) stone = ore_tile.x < 0.5 ? vec3(0.43, 0.47, 0.40) : vec3(0.36, 0.43, 0.48);
		if (ore_tile.x < 0.5 && ore_tile.y < 0.5) stone = vec3(0.31, 0.45, 0.54);
		material_color = stone * (0.32 + value * 0.68 + grain * 0.38 + fleck * 0.17);
		material_color *= 0.42 + diffuse * 0.72;
		float molten = ore_tile.x > 1.5 && ore_tile.y < 0.5 ? 1.0 : 0.10;
		material_color += vec3(0.86, 0.20, 0.045) * ember * molten * (0.59 + 0.04 * sin(visual_time * 2.4));
		vec3 face_color = stone * (0.62 + 0.57 * diffuse + 0.35 * fleck);
		material_color = mix(material_color, face_color, cuts * 0.81);
		// Light follows the steep facets leading the rock's motion, including
		// inherited fracture surfaces, without drawing a second perimeter mesh.
		float leading_bevel = smoothstep(0.34, 0.73, dot(normal.xy, travel_direction))*(1.0-normal.z);
		vec3 bevel_tint = returned ? vec3(0.20, 0.62, 0.77) : vec3(0.66, 0.43, 0.27);
		material_color += bevel_tint*leading_bevel*0.49;
	}
	material_color += vec3(0.22, 0.31, 0.32) * cuts * fresh_break * 0.20;
	material_color *= 1.0 - damage * 0.12;
	material_color = mix(material_color, vec3(0.80, 0.93, 1.0), hit_flash * 0.58);
	COLOR = vec4(material_color, color_alpha);
}
