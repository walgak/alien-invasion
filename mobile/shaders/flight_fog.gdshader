shader_type canvas_item;
render_mode unshaded;

uniform vec2 arena_size = vec2(540.0,960.0);
uniform float camera_left = 0.0;
uniform float visual_time = 0.0;
uniform float travel = 0.0;
uniform vec4 ship = vec4(270.0,700.0,0.0,0.0);
uniform vec2 ship_velocity = vec2(0.0);
uniform int wake_count = 0;
uniform vec4 wakes[12];

float hash21(vec2 p) {
	// Integer hashing remains stable in mobile fragment precision.
	uvec2 cell = uvec2(ivec2(p));
	uint value = cell.x*1597334677u ^ cell.y*3812015801u;
	value = (value^(value>>16u))*2146121005u;
	value = (value^(value>>15u))*2221713035u;
	return float((value^(value>>16u))&16777215u)/16777216.0;
}

float noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f*f*(3.0-2.0*f);
	return mix(mix(hash21(cell),hash21(cell+vec2(1.0,0.0)),f.x),
		mix(hash21(cell+vec2(0.0,1.0)),hash21(cell+vec2(1.0)),f.x),f.y);
}

void fragment() {
	vec2 at = UV*arena_size+vec2(camera_left,0.0);
	// Translation is in logical game pixels, making passing strands an honest
	// speed cue. Slow lateral shearing keeps the cloud banks from looking tiled.
	vec2 world = at-vec2(0.0,travel);
	vec2 p = world/vec2(275.0,220.0)+vec2(19.0,53.0);
	float bank = noise(p);
	float fold = noise(p*2.13+vec2(8.7,visual_time*0.025));
	vec2 wisps = world/vec2(112.0,28.0)+vec2(bank*2.5,fold*1.3);
	float detail = noise(wisps+vec2(visual_time*0.035,0.0));
	float density = smoothstep(0.37,0.82,bank*0.74+fold*0.26);
	density *= 0.30+0.70*smoothstep(0.20,0.85,detail);
	// A clear bow, split shoulders and a stirred tail follow the real ship. This
	// is strictly optical: combat positions and hit areas never change.
	vec2 relative = at-ship.xy;
	float c = cos(ship.z);
	float s = sin(ship.z);
	vec2 local = vec2(c*relative.x+s*relative.y,-s*relative.x+c*relative.y);
	float bow = 1.0-smoothstep(0.36,1.25,length(local/vec2(61.0,82.0)));
	float tail_y = max(local.y,0.0);
	float tail_width = 15.0+tail_y*0.24;
	float stir = sin(tail_y*0.055-visual_time*5.0)*min(tail_y*0.10,15.0);
	float tail = (1.0-smoothstep(tail_width*0.20,tail_width,abs(local.x-stir)));
	tail *= smoothstep(13.0,48.0,local.y)*(1.0-smoothstep(95.0,215.0,local.y));
	float clearing = ship.w*max(bow*0.95,tail*0.75);
	float shoulder = ship.w*(1.0-smoothstep(4.0,23.0,abs(abs(local.x)-47.0)));
	shoulder *= (1.0-smoothstep(25.0,106.0,abs(local.y)))*0.055;
	for (int i = 0; i < 12; i++) {
		if (i >= wake_count) { break; }
		vec2 d = (at-wakes[i].xy)/vec2(wakes[i].z,wakes[i].z*1.3);
		float hollow = 1.0-smoothstep(0.12,1.0,dot(d,d));
		clearing = max(clearing,hollow*wakes[i].w);
	}
	density = density*(1.0-clearing)+shoulder*density;
	// HUD and lower weapon row retain contrast without a visible rectangular cut.
	float edge = smoothstep(0.02,0.15,UV.y)*(1.0-smoothstep(0.81,0.98,UV.y));
	float alpha = density*(0.28+0.15*fold)*mix(0.48,1.0,edge);
	// Cool lit mist retains detailed eddies without a milky sheet over fire.
	vec3 color = mix(vec3(0.12,0.20,0.26),vec3(0.36,0.48,0.55),detail*0.62+bank*0.38);
	COLOR = vec4(color,alpha);
}
