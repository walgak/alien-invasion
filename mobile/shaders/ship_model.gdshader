shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque;
#include "res://shaders/hull_damage.gdshaderinc"
#include "res://shaders/armor_finish.gdshaderinc"
uniform sampler2D albedo : source_color, filter_linear_mipmap;
uniform bool side_ports = false;
uniform bool laser_port = false;
uniform bool recovering = false;
uniform float visual_time = 0.0;
uniform float display_exposure = 1.0;
varying float surface_kind;
varying vec3 facing;
void vertex() {
	surface_kind = COLOR.r;
	facing = (MODELVIEW_MATRIX*vec4(NORMAL,0.0)).xyz;
}
void fragment() {
	vec4 hull = texture(albedo,UV);
	float port_x = abs(UV.x-0.5);
	float cannon = step(0.193,port_x)*(1.0-step(0.246,port_x))*(1.0-smoothstep(0.467,0.498,UV.y));
	if (!side_ports) hull.a *= 1.0-cannon;
	if (surface_kind < 0.75) {
		// Ventral armor is metal, with service seams and twin engine conduits;
		// the cockpit glass appears only on the dorsal surface.
		float metal = dot(hull.rgb,vec3(0.28,0.55,0.17));
		vec2 plate = abs(fract(UV*vec2(14.0,19.0))-0.5);
		float seam = smoothstep(0.43,0.49,max(plate.x,plate.y));
		hull.rgb = mix(vec3(0.07,0.10,0.15)+metal*vec3(0.38,0.43,0.50),vec3(0.025,0.04,0.06),seam*0.65);
		float conduit = exp(-pow((abs(UV.x-0.5)-0.14)*100.0,2.0))*smoothstep(0.45,0.85,UV.y);
		hull.rgb += vec3(0.02,0.23,0.52)*conduit;
		if (surface_kind > 0.25) { hull.rgb *= 1.25; hull.a = 1.0-cannon*float(!side_ports); }
	}
	float blue = smoothstep(0.10,0.32,hull.b-max(hull.r,hull.g*0.77));
	hull.rgb += vec3(0.015,0.085,0.16)*blue*(0.7+0.3*sin(visual_time*3.0));
	if (laser_port) hull.rgb += vec3(0.32,0.7,0.9)*exp(-dot((UV-vec2(0.5,0.047))*vec2(95.0,35.0),(UV-vec2(0.5,0.047))*vec2(95.0,35.0)));
	if (recovering) hull.rgb = mix(hull.rgb,vec3(0.65,0.88,1.0),0.10+0.06*sin(visual_time*10.0));
	hull = damaged_hull(hull,UV);
	if (hull.a < 0.12) discard;
	// Coated silver plates share a light direction with enemies and minerals;
	// blue cockpit glass carries a compact specular reflection of its own.
	vec3 lit = fleet_armor(hull.rgb, facing, blue*0.58);
	vec2 canopy_uv = (UV-vec2(0.5,0.36))*vec2(18.0,7.0);
	float canopy = exp(-dot(canopy_uv,canopy_uv));
	float glint = pow(max(dot(normalize(facing),normalize(vec3(-0.25,0.40,1.0))),0.0),48.0);
	lit += vec3(0.35,0.69,0.93)*glint*canopy*0.22;
	// A tapered, steady canopy frame marks the collision core through fog.
	// UV anchoring keeps it attached to the dorsal hull during a roll.
	if (surface_kind > 0.75) {
		vec2 frame_uv = abs((UV-vec2(0.5,0.425))*vec2(23.5,7.0));
		float frame_edge = frame_uv.x+pow(frame_uv.y,1.75);
		float frame = smoothstep(0.65,0.80,frame_edge)*(1.0-smoothstep(0.94,1.10,frame_edge));
		float glass = (1.0-smoothstep(0.10,0.74,frame_edge))*0.16;
		lit = mix(lit,vec3(0.10,0.34,0.51),glass);
		lit = mix(lit,vec3(0.61,0.87,1.0),frame*0.82);
	}
	ALBEDO = lit*display_exposure;
}
