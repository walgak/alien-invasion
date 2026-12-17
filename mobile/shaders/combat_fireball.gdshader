shader_type canvas_item;
render_mode unshaded;
uniform vec4 plume_color : source_color = vec4(1.0,0.36,0.08,1.0);
uniform vec4 hot_color : source_color = vec4(1.0,0.83,0.59,1.0);
uniform float event_age = 0.0;
uniform float event_seed = 0.0;
uniform float light_strength = 1.0;
float hash(vec2 p) { return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
float noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p); f=f*f*(3.0-2.0*f);
	return mix(mix(hash(cell),hash(cell+vec2(1,0)),f.x),mix(hash(cell+vec2(0,1)),hash(cell+vec2(1,1)),f.x),f.y);
}
void fragment() {
	vec2 p = (UV-0.5)*2.0;
	float growth = 1.0-exp(-event_age*13.0);
	float radius = 0.13+growth*0.52;
	vec2 flow = p*5.0+vec2(event_seed*1.731,-event_age*3.0);
	float billow = noise(flow)*0.57+noise(flow*2.15+4.7)*0.29+noise(flow*4.7-2.8)*0.14;
	float density = radius-length(p)+(billow-0.5)*0.22*growth;
	float edge = smoothstep(-0.055,0.055,density);
	float heat = clamp(density/max(radius,0.05)*1.35+billow*0.30,0.0,1.0);
	float fire = 1.0-smoothstep(0.12,0.47,event_age);
	float white_heat = (1.0-smoothstep(0.035,0.16,event_age))*pow(heat,3.0);
	vec3 color = mix(plume_color.rgb*0.45,hot_color.rgb,heat);
	color = mix(color,vec3(0.94,0.985,1.0),white_heat*light_strength);
	float fold = 0.60+0.40*billow;
	COLOR = vec4(color*(0.95+0.35*heat)*light_strength,edge*fire*fold);
}
