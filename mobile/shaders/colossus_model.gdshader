shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque;
#include "res://shaders/armor_finish.gdshaderinc"
uniform float visual_time = 0.0;
uniform sampler2D armor_detail : source_color, filter_linear_mipmap;
uniform float remaining_health = 1.0;
uniform float charging = 0.0;
uniform int active_reactor = 0;
uniform vec3 reactor_health = vec3(1.0);
varying vec3 facing;
varying vec4 fittings;
varying float detached;

void vertex() {
	fittings = COLOR;
	detached = 0.0;
	if (COLOR.a > 0.01) {
		float wear = 1.0-remaining_health;
		float opening = smoothstep(0.12+COLOR.a*0.55,0.28+COLOR.a*0.55,wear);
		vec3 pivot = vec3((UV2-vec2(0.5))*800.0,75.0);
		pivot.y = -pivot.y;
		vec3 local = VERTEX-pivot;
		float angle = opening*(1.4+COLOR.a*2.4);
		local.xy = mat2(vec2(cos(angle),-sin(angle)),vec2(sin(angle),cos(angle)))*local.xy;
		local.xz = mat2(vec2(cos(angle*0.8),-sin(angle*0.8)),vec2(sin(angle*0.8),cos(angle*0.8)))*local.xz;
		vec2 direction = normalize(pivot.xy+vec2(0.01));
		VERTEX = pivot+local+vec3(direction*opening*130.0,opening*45.0);
		detached = opening;
	}
	facing = (MODELVIEW_MATRIX*vec4(NORMAL,0.0)).xyz;
}

void fragment() {
	if (detached>0.97) discard;
	float kind = fittings.r;
	int reactor = int(round(fittings.g*4.0))-1;
	float health = reactor==0 ? reactor_health.x : (reactor==1 ? reactor_health.y : reactor_health.z);
	float alive = reactor<0 ? 1.0 : smoothstep(0.0,0.1,health);
	float active = reactor==active_reactor ? 1.0 : 0.0;
	vec3 energy = vec3(1.0,0.31,0.075);
	float grain = fract(sin(dot(floor(UV*420.0),vec2(12.9898,78.233)))*43758.5453);
	float brush = sin(UV.y*1700.0)*0.016;
	vec3 armor = mix(vec3(0.14,0.18,0.23),vec3(0.43,0.49,0.56),smoothstep(0.08,0.31,kind));
	// Reuse only the existing fleet's mineral/metal grain. Geometry supplies
	// this carrier's distinct outline; no older boss silhouette is projected.
	vec2 detail_uv = vec2(0.08+fract(UV.x*13.7)*0.25,0.16+fract(UV.y*9.1)*0.58);
	float metal_detail = dot(texture(armor_detail,detail_uv).rgb,vec3(0.28,0.55,0.17));
	armor *= 0.92+metal_detail*0.25;
	armor *= 0.94+grain*0.08+brush;
	float seam = smoothstep(0.46,0.495,abs(fract(UV.y*32.0)-0.5));
	armor *= 1.0-seam*0.19;
	if (fittings.a>0.01) {
		vec2 local = (UV-UV2)*800.0;
		float channel = 1.0-smoothstep(0.7,1.6,abs(local.y+sin(local.x*0.07)*2.0));
		float border = 1.0-smoothstep(0.9,1.8,abs(abs(local.y)-15.0));
		float fastener = 1.0-smoothstep(1.3,2.5,length(vec2(abs(local.x)-28.0,abs(local.y)-12.0)));
		armor *= 1.0-channel*0.40-border*0.32-fastener*0.63;
		armor += vec3(0.07,0.10,0.14)*(1.0-smoothstep(1.3,1.8,length(vec2(abs(local.x)-28.0,abs(local.y)-12.0))));
	}
	float wear = 1.0-remaining_health;
	float crack = pow(1.0-abs(sin(UV.x*150.0+sin(UV.y*93.0)*2.0)),18.0)*wear;
	armor = mix(armor,vec3(0.015,0.022,0.03),crack*0.65);
	armor += energy*crack*(0.04+0.04*sin(visual_time*9.0+UV.y*83.0));
	float emitter = smoothstep(0.55,0.75,kind);
	float flow = 0.81+0.19*sin(visual_time*(2.3+charging*2.0)+UV.x*39.0+UV.y*21.0);
	float intensity = reactor<0 ? 0.52 : (0.05+active*0.95)*alive;
	vec2 core_center = vec2((reactor==0 ? -155.0 : (reactor==2 ? 155.0 : 0.0))/800.0+0.5,58.0/800.0+0.5);
	float core_radius = length((UV-core_center)*800.0)/25.0;
	float heart = 1.0-smoothstep(0.08,0.68,core_radius);
	vec3 powered = energy*flow*intensity*1.65+vec3(1.8,1.55,1.05)*heart*active*alive;
	vec3 paint = mix(armor,powered,emitter);
	paint *= reactor<0 ? 1.0 : mix(0.34,1.0,alive);
	vec3 lit = fleet_armor(paint,facing,emitter*0.9);
	vec3 normal = normalize(facing);
	float reflection = pow(max(dot(normal,normalize(vec3(-0.39,0.52,0.76))),0.0),13.0);
	float bevel_light = smoothstep(0.11,0.21,kind)*(1.0-smoothstep(0.25,0.31,kind));
	float rim = pow(1.0-abs(normal.z),3.1);
	lit += (vec3(0.18,0.25,0.31)*reflection*(0.55+bevel_light) +
		vec3(0.07,0.17,0.23)*rim)*(1.0-emitter)*(0.64+alive*0.36);
	ALBEDO = lit;
}
