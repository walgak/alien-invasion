// One authored planet, up to three companions and one resolved annulus.
// Values are sent when the next world enters the background, with no texture
// or node allocation in flight. Small details are continuous in globe space.
uniform int world_surface = 0;
uniform vec2 world_placement = vec2(0.47,148.0);
uniform vec4 world_shape = vec4(1.0,0.0,0.0,1.0);
uniform vec4 world_landmark = vec4(-0.2,-0.15,0.26,0.8);
uniform vec3 world_shadow = vec3(0.08,0.15,0.27);
uniform vec3 world_body = vec3(0.25,0.45,0.5);
uniform vec3 world_accent = vec3(0.56,0.73,0.8);
uniform vec4 world_air = vec4(0.40,0.66,0.88,0.5);
uniform float world_seed = 0.0;
uniform vec4 ring_extent = vec4(0.0); // Inner and outer radii, projected angle and aspect.
uniform vec4 ring_tint = vec4(0.0);
uniform int ring_pattern = 0;
uniform int moon_count = 0;
uniform vec4 moon_orbits[3]; // Radius, orbit axes, initial angle.
uniform vec4 moon_materials[3]; // Tint, material index.

mat2 planar_rotation(float angle) {
	return mat2(vec2(cos(angle),sin(angle)),vec2(-sin(angle),cos(angle)));
}

void place_layer(inout vec3 color, inout float opacity, vec3 light, float coverage) {
	color = color*(1.0-coverage)+light*coverage;
	opacity = opacity*(1.0-coverage)+coverage;
}

float filtered_band(float x, float start, float finish, float feather) {
	return smoothstep(start-feather,start+feather,x)*(1.0-smoothstep(finish-feather,finish+feather,x));
}

float impact_basin(vec2 p, float size) {
	float r = length(p) / max(size,0.001);
	float bowl = 1.0-smoothstep(0.57,1.0,r);
	float edge = filtered_band(r,0.82,0.99,0.12);
	float reflected_wall = clamp(dot(p/max(length(p),0.001),vec2(0.62,0.78)), -1.0,1.0);
	float terrace = filtered_band(r,0.53,0.63,0.10);
	return -0.27*bowl+edge*(0.09+reflected_wall*0.15)+terrace*0.08;
}

float spiral_cloud(vec2 p, float curl, float frequency) {
	float r = length(p);
	float a = atan(p.y,p.x+0.000001);
	float flow = 0.5+0.5*sin(r*frequency+sin(a*2.0+r*curl)*2.5+a*2.0);
	return smoothstep(0.18,0.86,flow)*exp(-r*r*1.30);
}

vec3 globe_material(vec3 normal, vec3 light_direction, float clock) {
	vec3 globe = normal;
	globe.xy = planar_rotation(world_shape.y)*globe.xy;
	float turn = world_shape.z+clock*0.003;
	globe.xz = planar_rotation(turn)*globe.xz;
	float strength = world_landmark.w;
	vec2 feature = globe.xy-world_landmark.xy;
	vec2 signature = feature / world_landmark.z;
	vec3 seed = vec3(world_seed*1.71+5.3,world_seed*2.41+17.5,world_seed*1.13+8.7);
	vec3 p = globe*world_shape.x;
	float sun = max(0.0,dot(normal,light_direction));
	vec3 half_light = normalize(light_direction+vec3(0.0,0.0,1.0));
	float specular = pow(max(0.0,dot(normal,half_light)),38.0);
	vec3 pigment;
	vec3 glow = vec3(0.0);
	float reflection = 0.0;

	if (world_surface == 0) {
		vec2 geographic = vec2(atan(globe.z,globe.x)/6.283185+0.5,0.5+asin(clamp(globe.y,-1.0,1.0))/3.141593);
		vec3 satellite = texture(ocean_world,geographic).rgb;
		float value = dot(satellite,vec3(0.2126,0.7152,0.0722));
		pigment = mix(vec3(value),satellite,0.73)*vec3(0.80,0.96,1.04);
		reflection = smoothstep(0.025,0.13,satellite.b-max(satellite.r,satellite.g))*0.16;
	} else if (world_surface == 1) {
		// Rotating jets, an equatorial stream and a unique elliptical storm eye.
		float eddy = noise3(p*6.8+seed);
		float small = noise3(p*vec3(10.0,29.0,15.0)+seed);
		float jet = p.y+eddy*0.080+(small-0.5)*0.026;
		float streams = 0.5+0.5*sin(jet*31.0+sin(jet*9.0)*1.40);
		float jet_cap = 0.5+0.5*sin(jet*69.0+sin(p.x*8.0+eddy)*1.45);
		float latitude = 0.5+0.5*cos(p.y*13.0+0.9);
		pigment = mix(world_shadow,world_body,0.28+streams*0.48+jet_cap*0.12);
		pigment = mix(pigment,world_accent,(0.14+0.25*latitude)*streams);
		vec2 storm = signature*vec2(0.77,1.62);
		float swirl = spiral_cloud(storm,3.6,17.0);
		pigment = mix(pigment,world_accent,swirl*strength*0.68);
		pigment = mix(pigment,world_shadow,(1.0-smoothstep(0.09,0.27,length(storm)))*strength*0.55);
	} else if (world_surface == 2) {
		// Offset shelves, milky frozen uplands, and thin aquamarine meltwater leads.
		float shelves = terrain(p*4.7+seed);
		float mineral = noise3(p*31.0+seed);
		float ridge = sin(p.x*19.0+p.y*13.0+shelves*7.0)*sin(p.y*13.0-p.z*11.0+shelves*3.2);
		float leads = 1.0-smoothstep(0.026,0.12,abs(ridge));
		float iceberg = smoothstep(0.29,0.53,shelves-0.09*exp(-dot(signature,signature)));
		pigment = mix(world_shadow,world_body,iceberg);
		pigment = mix(pigment,world_accent,smoothstep(0.45,0.77,shelves+mineral*0.18)*0.81);
		pigment = mix(pigment,world_shadow,leads*0.48*strength);
		reflection = (1.0-iceberg)*0.17;
	} else if (world_surface == 3 || world_surface == 12) {
		// Canyon worlds have terrace lips. Dune worlds have flowing ridge waves.
		float relief = terrain(p*6.5+seed);
		float fines = noise3(p*35.0+seed);
		float ridge_flow = p.y*22.0+sin(p.x*7.0+p.z*6.0)*1.5+relief*4.0;
		float dunes = 0.5+0.5*sin(ridge_flow+sin(ridge_flow*0.35)*1.80);
		float canyon_x = feature.y+sin(feature.x*8.0+0.3)*world_landmark.z*0.35;
		float cleft = length(vec2(canyon_x*3.1,feature.x*0.62))/world_landmark.z;
		float cut = 1.0-smoothstep(0.12,0.61,cleft);
		float terraces = filtered_band(cleft,0.30,0.67,0.10);
		float h = mix(relief,dunes,world_surface==3 ? 0.23 : 0.64);
		pigment = mix(world_shadow,world_body,smoothstep(0.16,0.61,h));
		pigment = mix(pigment,world_accent,smoothstep(0.44,0.81,h+fines*0.14)*0.66);
		pigment = mix(pigment,world_shadow*0.68,cut*strength*(world_surface==3 ? 0.91 : 0.75));
		pigment += world_accent*terraces*strength*0.10;
	} else if (world_surface == 4 || world_surface == 14) {
		// Sharp fissure veins across black glass or volcanic plates. Emission is
		// bounded so a night-side detail never competes with hostile fire.
		float plates = terrain(p*6.0+seed);
		float texture_grit = noise3(p*38.0+seed);
		float vein = sin(p.x*21.0+p.z*13.0+plates*8.0)+sin(p.y*23.0-p.z*16.0+plates*6.0)*0.85;
		float edge = 1.0-smoothstep(0.025,0.13,abs(vein));
		float chamber = exp(-dot(signature,signature)*0.8);
		float eruption = smoothstep(0.38,0.66,plates+0.28*chamber);
		pigment = mix(world_shadow,world_body,plates*0.72+texture_grit*0.18);
		pigment *= 0.78+impact_basin(feature,world_landmark.z)*1.22;
		pigment += world_accent*edge*0.11*eruption;
		glow = world_accent*edge*eruption*(world_surface==14 ? 0.076 : 0.20)*strength;
		reflection = world_surface==14 ? (1.0-plates)*0.13 : 0.01;
	} else if (world_surface == 5 || world_surface == 8) {
		// Ocean basins and overcast worlds use distinct cloud cover and highlight.
		float drift = noise3(p*3.6+seed);
		float vapor = noise3(p*8.7+seed+drift*1.1);
		float front = 0.5+0.5*sin(p.y*19.0+sin(p.x*11.0+drift*4.0)*1.8+vapor*4.1);
		float swirl = spiral_cloud(signature*vec2(0.95,1.16),4.7,18.0)*strength;
		float overcast = world_surface==8 ? 0.62 : 0.17;
		float cloud = smoothstep(0.36,0.84,vapor*0.65+front*0.24+swirl*0.40+overcast*0.28);
		pigment = mix(world_shadow,world_body,overcast+drift*0.23);
		pigment = mix(pigment,world_accent,cloud*(world_surface==8 ? 0.73 : 0.67));
		reflection = (1.0-cloud)*(world_surface==5 ? 0.42 : 0.028);
	} else if (world_surface == 6) {
		// Folded mineral sheets break across a signature shear fault.
		float bend = terrain(p*5.9+seed);
		float veins = 0.5+0.5*sin(p.y*39.0+sin(p.x*10.0+sin(p.z*7.0))*1.7+bend*6.2);
		float layers = smoothstep(0.24,0.78,veins+bend*0.16);
		float crystal = smoothstep(0.78,0.95,veins)*exp(-dot(signature,signature)*0.66);
		pigment = mix(world_shadow,world_body,0.20+layers*0.68);
		pigment = mix(pigment,world_accent,layers*0.35+crystal*strength*0.47);
		pigment *= 0.97+impact_basin(feature,world_landmark.z)*strength*0.67;
		reflection = 0.09+crystal*0.14;
	} else if (world_surface == 7) {
		// Oblique crater walls and ejected, radial material remain at thumbnail scale.
		float grit = terrain(p*17.0+seed);
		float crater = impact_basin(feature,world_landmark.z)*strength;
		crater += impact_basin(feature+vec2(0.45,-0.16),world_landmark.z*0.63)*0.75;
		crater += impact_basin(feature+vec2(-0.34,-0.37),world_landmark.z*0.45)*0.68;
		float ray = sin(atan(feature.y,feature.x+0.000001)*17.0+grit*2.6);
		float ejecta = smoothstep(0.46,0.87,ray)*filtered_band(length(signature),0.93,2.36,0.32);
		pigment = mix(world_shadow,world_body,smoothstep(0.20,0.71,grit));
		pigment = mix(pigment,world_accent,ejecta*strength*0.20);
		pigment += world_body*crater;
	} else if (world_surface == 11) {
		// Constructed shell with continuous latitudinal trenches, panel bevels,
		// and a recessed landmark. Gold or cyan conduits are emissive at night.
		float longitude = atan(globe.x,globe.z);
		float latitude = asin(clamp(globe.y,-1.0,1.0));
		vec2 panel = vec2(longitude,latitude)*vec2(3.2,4.1)*world_shape.x;
		vec2 seam = abs(fract(panel)-0.5);
		float h = smoothstep(0.41,0.48,max(seam.x,seam.y));
		float groove = 1.0-smoothstep(0.033,0.093,abs(latitude));
		float ribs = 0.5+0.5*sin(longitude*16.0);
		float route = filtered_band(abs(latitude),0.055,0.075,0.014);
		float hatch = exp(-dot(signature*vec2(0.9,1.6),signature*vec2(0.9,1.6))*4.0);
		pigment = mix(world_shadow,world_body,0.64-h*0.29+noise(floor(panel)+world_seed)*0.25);
		pigment *= 1.0-groove*0.58-hatch*0.55;
		pigment += world_accent*(route*0.16+h*0.04);
		glow = world_accent*(route*ribs*0.13+hatch*ribs*0.21)*strength;
		reflection = (1.0-h)*0.18;
	} else {
		// Temperate continents, giant polar caps and a twilight settlement world.
		float land = terrain(p*3.45+seed);
		float highland = noise3(p*21.0+seed);
		float threshold = world_surface==9 ? 0.44 : (world_surface==10 ? 0.39 : 0.46);
		float mainland = smoothstep(threshold-0.035,threshold+0.045,land+0.07*exp(-dot(signature,signature))*strength);
		float ice = smoothstep(0.49,0.79,abs(globe.y)+(land-0.5)*0.75);
		float coastline = filtered_band(land,threshold-0.047,threshold+0.035,0.03);
		float clouds = noise3(p*8.7+seed*1.4);
		pigment = mix(world_shadow,world_body,mainland);
		pigment = mix(pigment,world_accent,mainland*smoothstep(0.39,0.75,highland)*0.30);
		if (world_surface==10) {
			pigment = mix(pigment,world_accent,ice*0.88);
		} else {
			pigment += world_accent*(ice*0.14+coastline*0.13+smoothstep(0.61,0.84,clouds)*0.17);
		}
		if (world_surface==13) {
			float cities = smoothstep(0.72,0.91,noise3(p*74.0+seed));
			glow = world_accent*cities*mainland*(1.0-sun)*0.18;
		}
		reflection = (1.0-mainland)*0.18;
	}
	return max(pigment,vec3(0.0))*(0.028+sun*0.40)+glow+world_accent*specular*reflection;
}

void paint_moons(vec2 at, vec2 center, float size, vec3 light, float clock, bool near_side,
		inout vec3 color, inout float opacity) {
	for (int i=0;i<3;i++) {
		if (i>=moon_count) { break; }
		vec4 orbit = moon_orbits[i];
		float phase = orbit.w + clock*(0.003+float(i)*0.0014);
		if ((sin(phase)>=0.0) != near_side) { continue; }
		vec2 moon_center = center + size*planar_rotation(-world_shape.y*0.26)
			* vec2(cos(phase)*orbit.y,sin(phase)*orbit.z);
		float moon_size = size*orbit.x;
		vec2 local = (at-moon_center)/moon_size;
		if (dot(local,local)>2.8) { continue; }
		vec2 tide = tidal_force(moon_center);
		float stress = clamp(length(tide)*0.82,0.0,0.67);
		vec2 axis = normalize(tide+vec2(0.0001));
		float along = dot(local,axis);
		vec2 moon = local-axis*along*stress*0.24;
		float r = length(moon);
		if (r<1.05) {
			vec3 normal = vec3(moon,sqrt(max(0.0,1.0-r*r)));
			float sun = max(0.0,dot(normal,light));
			float grit = noise(moon*10.0+world_seed+float(i));
			float basin = impact_basin(moon-vec2(-0.22,-0.08),0.36)+impact_basin(moon-vec2(0.31,0.37),0.19);
			vec4 material = moon_materials[i];
			vec3 pigment = material.rgb*(0.63+grit*0.36+basin);
			if (material.a>0.5 && material.a<1.5) {
				pigment = mix(pigment,material.rgb*1.2,smoothstep(0.39,0.70,grit)*0.55);
			} else if (material.a>2.5) {
				float groove = 1.0-smoothstep(0.022,0.081,abs(moon.y+moon.x*0.18));
				pigment *= 1.0-groove*0.62;
			}
			float fault = 1.0-smoothstep(0.013,0.047,abs(sin(moon.x*8.0+sin(moon.y*9.0)*1.2)));
			pigment *= 1.0-fault*stress*0.84;
			float alpha = 1.0-smoothstep(1.0-1.1/moon_size,1.0+0.15/moon_size,r);
			place_layer(color,opacity,pigment*(0.040+sun*0.38),alpha);
		}
		// Bounded fragments beside the stressed limb, as distant scenery only.
		if (stress>0.08 && r>0.84) {
			for (int fragment=0;fragment<4;fragment++) {
				float seed=hash21(vec2(float(fragment)+world_seed,float(i)*3.2+51.7));
				float travel=fract(clock*(0.10+seed*0.035)+seed);
				vec2 chip=axis*(1.0+travel*1.1*stress)+vec2(-axis.y,axis.x)*(seed-0.5)*0.64;
				float extent=mix(0.045,0.086,seed);
				float alpha=(1.0-smoothstep(extent*0.59,extent,length(local-chip)))*stress*sin(travel*3.141593);
				place_layer(color,opacity,moon_materials[i].rgb*0.27,alpha);
			}
		}
	}
}

void paint_world(vec2 p, float travel, float span, inout vec3 color, inout float opacity) {
	float local_travel = mod(travel,span);
	float clock = local_travel/22.0;
	vec2 center = vec2(arena_size.x*world_placement.x,local_travel-300.0);
	float size = world_placement.y;
	vec2 local = (p-center)/size;
	if (dot(local,local)>9.0) { return; }
	vec3 light = normalize(mix(world_light,sector_light,0.20));
	vec2 planet = local/vec2(1.0,world_shape.w);
	float r = length(planet);
	float ring_alpha = 0.0;
	vec3 ring_color = vec3(0.0);
	float ring_depth = 0.0;
	if (ring_tint.a>0.0) {
		mat2 rotate = planar_rotation(ring_extent.z);
		vec2 ring = rotate*local;
		float ring_r = length(ring/vec2(1.0,ring_extent.w));
		float width = ring_extent.y-ring_extent.x;
		float band_position = (ring_r-ring_extent.x)/width;
		// Footprint follows projected radial distance, including steep rings.
		// There are no per-pixel grain hashes or point sprites in an annulus.
		float footprint = clamp(fwidth(ring_r)/width*0.63,0.007,0.11);
		float outer = filtered_band(band_position,0.0,1.0,footprint*1.8);
		if (outer>0.0) {
			float deposit = 0.0;
			if (ring_pattern==0) {
				deposit = 0.78+0.14*smoothstep(0.18,0.51,band_position);
				deposit *= 1.0-0.78*filtered_band(band_position,0.63,0.71,footprint);
			} else if (ring_pattern==1) {
				deposit = filtered_band(band_position,0.09,0.28,footprint)*0.74
					+ filtered_band(band_position,0.57,0.80,footprint)*0.91;
			} else if (ring_pattern==2) {
				deposit = (0.86+0.14*filtered_band(band_position,0.18,0.58,footprint))
					*(1.0-0.88*filtered_band(band_position,0.31,0.37,footprint));
			} else if (ring_pattern==3) {
				float dust = (band_position-0.44)*2.7;
				deposit = exp(-dust*dust)*0.56+filtered_band(band_position,0.72,0.86,footprint)*0.19;
			} else {
				deposit = filtered_band(band_position,0.08,0.25,footprint)*0.92
					+ filtered_band(band_position,0.38,0.64,footprint)*0.71
					+ filtered_band(band_position,0.79,0.91,footprint)*0.49;
			}
			float tilt = sqrt(max(0.0,1.0-ring_extent.w*ring_extent.w));
			ring_depth = ring.y*tilt/ring_extent.w;
			vec3 sample_at = vec3(local,ring_depth);
			float toward_light = max(0.0,-dot(sample_at,light));
			float cast_shadow = (1.0-smoothstep(0.85,1.05,length(sample_at+light*toward_light)))
				*smoothstep(0.0,0.22,toward_light);
			vec3 ring_normal = vec3(transpose(rotate)*vec2(0.0,-tilt),ring_extent.w);
			float sunlight = abs(dot(ring_normal,light));
			float sheen = 0.82+0.18*cos(band_position*12.0+0.7);
			ring_color = ring_tint.rgb*(0.26+0.44*sunlight)*sheen*(1.0-cast_shadow*0.85);
			ring_alpha = outer*clamp(deposit,0.0,1.0)*ring_tint.a;
		}
	}
	paint_moons(p,center,size,light,clock,false,color,opacity);
	if (ring_depth<0.0) { place_layer(color,opacity,ring_color,ring_alpha); }
	if (r<1.22) {
		vec3 normal = vec3(planet,sqrt(max(0.0,1.0-r*r)));
		float rim = max(0.0,dot(normalize(vec3(planet,0.09)),light));
		if (world_air.a>0.0) {
			vec2 tide = tidal_force(center);
			float air_r = length(planet-tide*0.024*smoothstep(0.75,1.13,r));
			float falloff = mix(67.0,23.0,world_air.a);
			float scatter = exp(-max(0.0,air_r-1.0)*falloff)*(0.10+rim*0.80)*world_air.a;
			place_layer(color,opacity,world_air.rgb*0.55,scatter*(1.0-smoothstep(1.12,1.22,r)));
		}
		if (r<1.02) {
			float alpha = 1.0-smoothstep(1.0-0.78/size,1.0+0.60/size,r);
			if (alpha>0.0) {
				vec3 pigment = globe_material(normal,light,clock);
				pigment += world_air.rgb*pow(1.0-normal.z,3.8)*(0.013+rim*0.17)*world_air.a;
				place_layer(color,opacity,pigment,alpha);
			}
		}
	}
	if (ring_depth>=0.0) { place_layer(color,opacity,ring_color,ring_alpha); }
	paint_moons(p,center,size,light,clock,true,color,opacity);
}
