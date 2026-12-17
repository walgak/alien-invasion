shader_type spatial;
render_mode unshaded, cull_back, depth_draw_opaque;
#include "res://shaders/hull_damage.gdshaderinc"
#include "res://shaders/armor_finish.gdshaderinc"
uniform sampler2D albedo : source_color, filter_linear_mipmap;
uniform bool procedural_hull = false;
uniform vec4 emission_color : source_color = vec4(0.7,0.3,1.0,1.0);
uniform float visual_time = 0.0;
varying float surface_kind;
varying vec3 facing;
varying vec4 plate_finish;
varying vec3 hull_normal;

void vertex() {
	surface_kind = COLOR.r;
	plate_finish = COLOR;
	hull_normal = NORMAL;
	VERTEX.xy = damaged_vertex(VERTEX.xy);
	facing = (MODELVIEW_MATRIX*vec4(NORMAL,0.0)).xyz;
}

vec3 reference_finish(vec2 uv) {
	vec4 hull = texture(albedo,uv);
	float purple = smoothstep(0.025,0.19,min(hull.r,hull.b)-hull.g);
	float value = max(max(hull.r,hull.g),hull.b);
	if (surface_kind < 0.75) {
		float metal = dot(hull.rgb,vec3(0.28,0.55,0.17));
		vec2 plates = abs(fract(uv*vec2(12.0,17.0))-0.5);
		float seam = smoothstep(0.44,0.49,max(plates.x,plates.y));
		hull.rgb = mix(vec3(0.12,0.14,0.20)+metal*0.44,vec3(0.025,0.03,0.05),seam*0.6);
		hull.rgb += emission_color.rgb*purple*0.22;
		// Opaque edge walls connect the upper armor to the enclosed belly.
		if (surface_kind>0.25) hull.a=1.0;
	} else {
		hull.rgb = mix(hull.rgb,emission_color.rgb*value+vec3(pow(value,5.0)*0.22),purple);
	}
	hull = damaged_hull(hull,uv);
	if (hull.a<0.12) discard;
	return fleet_armor(hull.rgb,facing,purple*0.70) + emission_color.rgb*purple*(0.014+0.006*sin(visual_time*3.0));
}

void fragment() {
	if (procedural_hull) {
		float emitter = step(plate_finish.a,0.5);
		float grit = damage_hash(floor(UV*320.0));
		float metal = smoothstep(0.15,0.43,dot(plate_finish.rgb,vec3(0.28,0.55,0.17)));
		float dorsal = smoothstep(0.55,0.94,hull_normal.z);
		float brush = sin(UV.y*1340.0+UV.x*15.0)*0.012;
		float machining = sin(UV.x*186.0+sin(UV.y*37.0))*sin(UV.y*137.0)*0.014;
		vec3 plate = plate_finish.rgb*(0.91+0.08*grit+brush+machining);
		// A broken reflection ribbon suggests curved coated metal across the
		// large armor leaves. Fine scoring uses fixed UVs and cannot shimmer.
		float ribbon = exp(-pow((UV.x-0.34-UV.y*0.13)*9.0,2.0));
		plate += vec3(0.13,0.18,0.23)*ribbon*dorsal*metal*0.25;
		vec2 stencil = abs(fract(UV*vec2(19.0,13.0))-vec2(0.5));
		float etch = smoothstep(0.41,0.47,stencil.y)*(1.0-smoothstep(0.17,0.24,stencil.x));
		plate *= 1.0-etch*dorsal*metal*0.12;
		vec3 powered = emission_color.rgb*(0.71+0.055*sin(visual_time*5.0+UV.y*22.0)) + vec3(0.16);
		vec4 hull = damaged_hull(vec4(mix(plate,powered,emitter),1.0),UV);
		if (hull.a<0.12) discard;
		ALBEDO = fleet_armor(hull.rgb,facing,emitter*0.90);
	} else {
		ALBEDO = reference_finish(UV);
	}
}
