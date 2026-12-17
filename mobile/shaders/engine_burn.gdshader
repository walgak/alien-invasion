shader_type canvas_item;
render_mode unshaded, blend_add;
uniform vec4 engine_color : source_color = vec4(0.145,0.55,1.0,1.0);
uniform float engine_load = 0.0;
uniform float visual_time = 0.0;
uniform float phase = 0.0;
uniform vec2 surface_size = vec2(38.08,228.0);
uniform vec2 nozzle_pixel = vec2(19.04,2.0);
uniform float nozzle_width = 5.6;
uniform bool curved_plume = false;
uniform vec4 path_points[13];
uniform int path_count = 2;
uniform float plume_length = 221.0;
uniform float path_length = 221.0;
uniform bool captured = false;
uniform vec4 horizons[8];
uniform int horizon_count = 0;
uniform float gravity_tail_strength = 0.0;

float hash(vec2 p) { return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
float noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p); f=f*f*(3.0-2.0*f);
	return mix(mix(hash(cell),hash(cell+vec2(1,0)),f.x),mix(hash(cell+vec2(0,1)),hash(cell+vec2(1,1)),f.x),f.y);
}

void fragment() {
	// The hot mouth opens into turbulent, feathery plasma. Longitudinal advection
	// moves noise out of the nozzle; no strokes define the flame silhouette.
	// Rising engine effort is unmistakable well before the event horizon. The
	// dormant nozzle remains the same small light; color still comes from its owner.
	float effort = pow(clamp(engine_load,0.0,1.0),0.58);
	vec2 pixel = UV * surface_size - nozzle_pixel;
	float along = pixel.y;
	float across = pixel.x;
	float visibility = smoothstep(-1.0,2.0,along);
	float stream_length = mix(19.2,221.0,effort);
	float convergence = 1.0;
	if (curved_plume) {
		// One bounded centerline warps the entire plasma, including its hot core.
		// Use distance to the finite segment, avoiding an infinite tail endcap.
		float closest = 1e20;
		for (int i = 0; i < 12; i++) {
			if (i + 1 >= path_count) { break; }
			vec2 a = path_points[i].xy;
			vec2 step = path_points[i+1].xy - a;
			float t = clamp(dot(pixel-a,step)/max(dot(step,step),0.0001),0.0,1.0);
			vec2 offset = pixel - (a + step*t);
			float distance_squared = dot(offset,offset);
			if (distance_squared < closest) {
				closest = distance_squared;
				along = mix(path_points[i].z,path_points[i+1].z,t);
				across = sqrt(distance_squared) * (step.y*offset.x-step.x*offset.y < 0.0 ? -1.0 : 1.0);
			}
		}
		stream_length = plume_length;
		// Nothing can shine past the first horizon intersection. The narrow
		// terminal stream fades INTO the near rim, with no far-side exhaust.
		visibility = step(0.001,path_length) * smoothstep(0.0,2.0,along);
		if (captured) {
			float remaining = max(path_length-along,0.0);
			convergence = mix(0.20,1.0,smoothstep(0.0,32.0,remaining));
			visibility *= smoothstep(0.0,3.5,remaining);
		}
		// A hole can catch the outer plasma while missing the centerline. Its
		// shadow persists beyond the far rim, rather than just masking the disk.
		float ray_length_squared = max(dot(pixel,pixel),0.0001);
		for (int hole = 0; hole < 8; hole++) {
			if (hole >= horizon_count) { break; }
			vec3 horizon = horizons[hole].xyz;
			float c = dot(horizon.xy,horizon.xy)-horizon.z*horizon.z;
			float b = -dot(horizon.xy,pixel);
			float discriminant = b*b-ray_length_squared*c;
			if (c <= 0.0) {
				visibility = 0.0;
			} else if (discriminant >= 0.0) {
				float entry = (-b-sqrt(discriminant))/ray_length_squared;
				if (entry >= 0.0 && entry <= 1.0) { visibility = 0.0; }
			}
		}
	}
	float y = max(along-2.1,0.0)/max(stream_length,1.0);
	float x = across / (nozzle_width*3.4*convergence);
	vec2 nozzle_uv = vec2(x*0.5+0.5,(along+2.0)/228.0);
	float clock = visual_time*7.0+phase;
	float n = noise(vec2(x*9.0+phase,y*11.0-clock));
	float fine = noise(vec2(x*23.0-phase,y*29.0-clock*1.8));
	float curl = sin(y*22.0-clock*1.7+sin(y*9.0+clock))*0.13*y;
	// A collimated blue jet narrows into a finely torn tail. Small pressure
	// diamonds give it thrust and material weight without a blurry flame cloud.
	float spread = sin(clamp(y,0.0,1.0)*3.14159);
	float taper = pow(max(1.0-y,0.0),0.62);
	float width = (0.155+0.09*effort)*taper + 0.06*spread + (n-0.5)*0.07*y;
	float profile = exp(-pow(abs(x+curl*0.35)/max(width,0.035),2.0)*1.8);
	float tail = (1.0-smoothstep(0.35,1.0,y)) * smoothstep(0.0,0.022,nozzle_uv.y);
	float plasma = profile * tail * (0.73+n*0.22+fine*0.13);
	float core_width = 0.055+0.026*taper+(fine-0.5)*0.018*y;
	float pressure = 0.80+0.20*cos(along/max(nozzle_width*1.45,1.0)*6.28318-clock*1.1);
	float core = exp(-pow(abs(x+curl*0.15)/max(core_width,0.025),2.0)*1.5) * (1.0-smoothstep(0.30,0.85,y))*pressure;
	float bloom = exp(-abs(x)*11.0)*(1.0-smoothstep(0.02,0.55,y))*0.13;
	vec3 hot = mix(engine_color.rgb,vec3(0.94,0.985,1.0),0.92);
	vec3 color = mix(engine_color.rgb,hot,clamp(core*0.95,0.0,1.0));
	float alpha = clamp(plasma+core*0.38+bloom,0.0,1.0) * (1.0-smoothstep(0.92,1.0,abs(x))) * visibility;
	// Cool wisps share the curved stream and its capture boundary; there is
	// no separate straight jet left to shine through a black hole.
	float fraction = max(along-6.0,0.0) / max(stream_length,1.0);
	across /= convergence;
	float wisps = 0.0;
	for (int i = 0; i < 3; i++) {
		float strand = float(i)-1.0;
		float swirl = sin(fraction*12.0-clock*0.65+strand*2.1) * fraction * (4.0+9.0*fraction);
		float center = swirl + strand*(3.0+fraction*7.0);
		float feather = noise(vec2(across*0.17+strand*9.0,along*0.06-clock*0.6));
		float width = 2.0+fraction*7.0+feather*5.0;
		float feather_distance = (across-center)/max(width,1.0);
		float envelope = exp(-feather_distance*feather_distance);
		wisps += envelope * (0.35+feather*0.65) * smoothstep(0.0,0.10,fraction) * (1.0-smoothstep(0.35,1.0,fraction));
	}
	wisps *= gravity_tail_strength * 0.15 * visibility;
	vec3 weighted = color*(1.0+effort*0.38)*alpha + engine_color.rgb*wisps;
	float combined_alpha = clamp(alpha+wisps,0.0,1.0);
	COLOR = vec4(weighted/max(combined_alpha,0.001),combined_alpha);
}
