shader_type canvas_item;
render_mode unshaded;
#include "res://shaders/hull_damage.gdshaderinc"
uniform int boss_kind = 0;
uniform float visual_time = 0.0;
uniform float charging = 0.0;
uniform float remaining_health = 1.0;
uniform float breach_open[6];
varying vec4 vertex_tint;

void vertex() {
	vertex_tint = COLOR;
	// The outer pieces hover about their sockets; the central reactor and
	// spear tips remain anchored. This mesh is entirely a CanvasItem in 2D.
	vec2 p = VERTEX / 272.0;
	float floating = smoothstep(0.23, 0.37, abs(p.x));
	float breathe = sin(visual_time * 1.4 + abs(p.y) * 5.0);
	VERTEX.x += sign(p.x) * floating * (breathe * 1.6 + charging * 2.0);
	VERTEX.y += floating * sin(visual_time * 1.1 + p.y * 6.0) * 1.2;
	// Failing outer armor loosens slowly. No fast whole-hull jitter: it made
	// otherwise continuous animation look as though frames were being skipped.
	float wear = 1.0 - remaining_health;
	VERTEX += normalize(p + vec2(0.0001)) * floating * wear * wear * (4.0 + sin(visual_time * 1.7 + p.y * 9.0) * 1.8);
}

// Progressive torn panels, scored seams and exposed hot fractures. Health is
// continuous; each breach grows in place instead of jumping between sprites.
vec4 structural_damage(vec4 art, vec2 uv, vec3 energy) {
	float wear = clamp(1.0-remaining_health,0.0,1.0);
	float radius = length(uv-vec2(0.5, boss_kind == 2 ? 0.477 : 0.495));
	float armor = smoothstep(boss_kind == 2 ? 0.10 : 0.17, boss_kind == 2 ? 0.15 : 0.23, radius);
	vec2 cell = floor(uv*18.0);
	vec2 local = fract(uv*18.0)-vec2(0.5);
	float seed = damage_hash(cell+vec2(13.0,7.0));
	float grit = damage_hash(floor(uv*150.0));
	float activated = smoothstep(0.04+seed*0.55,0.40+seed*0.55,wear)*armor;
	float diagonal = abs(local.x+local.y*(seed>0.5 ? 0.65 : -0.65));
	float cracks = (1.0-smoothstep(0.025,0.075,diagonal+(grit-0.5)*0.06))*activated;
	art.rgb *= 1.0-activated*0.35;
	art.rgb = mix(art.rgb,vec3(0.007,0.012,0.018),cracks*0.78);
	art.rgb += energy*cracks*(0.22+wear*0.4)*(0.75+0.25*sin(visual_time*2.9+seed*11.0));
	// Six broad, irregular breaches occupy the armor, never the active core.
	// Alternating left/right sites give each quarter of health a clear new tear.
	float holes = 0.0;
	float scorched = 0.0;
	float rim = 0.0;
	float side_wall = 0.0;
	vec3 wall_color = vec3(0.0);
	for (int i=0; i<6; i++) {
		float k = float(i);
		vec2 center;
		if (i==0) { center=vec2(0.17,0.48); }
		else if (i==1) { center=vec2(0.77,0.66); }
		else if (i==2) { center=vec2(0.50,0.18); }
		else if (i==3) { center=vec2(0.28,0.28); }
		else if (i==4) { center=vec2(0.51,0.85); }
		else { center=vec2(0.84,0.40); }
		float growth = breach_open[i];
		vec2 offset = (uv-center)*vec2(1.0,0.85+mod(k,2.0)*0.4);
		float edge_angle = atan(offset.y,offset.x);
		float torn = 1.0+sin(edge_angle*3.0+k)*0.23+sin(edge_angle*7.0-k)*0.12;
		float distance_to_cut = length(offset)*torn+(damage_hash(floor(uv*88.0))-0.5)*0.014;
		float breach_radius = growth*(0.050+mod(k,3.0)*0.013)*(1.0+wear*0.32);
		scorched=max(scorched,(1.0-smoothstep(breach_radius,breach_radius+0.028,distance_to_cut))*growth);
		// A recessed back opening sits behind a thick, directionally lit cut.
		// Slight parallax shifts the back wall while the armor lip stays fixed.
		vec2 depth_shift=vec2(0.008+sin(visual_time*0.4)*0.003,0.012)*growth;
		float back_distance=length(offset-depth_shift)*torn;
		float front_cut=(1.0-smoothstep(breach_radius-0.006,breach_radius+0.001,distance_to_cut))*growth;
		float back_cut=(1.0-smoothstep(max(0.0,breach_radius-0.014),max(0.001,breach_radius-0.008),back_distance))*growth;
		float wall=front_cut*(1.0-back_cut);
		vec3 cut_normal=normalize(vec3(-offset.x,-offset.y,0.025));
		float lighting=0.20+0.80*max(0.0,dot(cut_normal,normalize(vec3(-0.6,-0.8,0.7))));
		float strata=0.65+0.35*sin(back_distance*1300.0+k);
		if (wall>side_wall) {
			wall_color=vec3(0.19,0.23,0.29)*lighting*strata+energy*0.045;
			side_wall=wall;
		}
		holes=max(holes,front_cut*back_cut);
		rim=max(rim,exp(-abs(distance_to_cut-breach_radius)*380.0)*growth);
	}
	scorched*=armor;
	holes*=armor;
	rim*=armor;
	art.rgb=mix(art.rgb,art.rgb*0.18+vec3(0.008,0.010,0.015),scorched*0.86);
	art.rgb=mix(art.rgb,wall_color,side_wall*armor);
	art.rgb+=rim*(vec3(0.3,0.33,0.38)+energy*(0.35+wear*0.32));
	art.a*=1.0-holes;
	return art;
}

void fragment() {
	vec2 center = vec2(0.5, boss_kind == 2 ? 0.477 : 0.495);
	vec2 p = UV - center;
	float radius = length(p);
	float angle = atan(p.y, p.x);
	// Refracting the painted plasma makes the core flow visibly. The falloff
	// anchors the metal casing, so the reactor never spins the whole boss.
	float flow_mask = 1.0-smoothstep(boss_kind == 0 ? 0.11 : 0.055, boss_kind == 0 ? 0.19 : 0.12, radius);
	float twist = flow_mask * (sin(visual_time*0.64)*1.2+sin(visual_time*0.97+radius*18.0)*0.16) * (boss_kind == 0 ? -1.0 : 1.0);
	mat2 spin = mat2(vec2(cos(twist),sin(twist)),vec2(-sin(twist),cos(twist)));
	vec2 sampling_uv = center + spin*p;
	vec4 art = texture(TEXTURE, sampling_uv);
	vec3 energy = boss_kind == 0 ? vec3(0.64,0.20,1.0) : (boss_kind == 1 ? vec3(0.20,0.66,1.0) : vec3(1.0,0.38,0.06));
	float emissive = boss_kind == 0 ? max(art.b-art.g*1.2,0.0) : (boss_kind == 1 ? max(art.b-art.r*1.1,0.0) : max(art.r-art.b*1.3,0.0));
	float direction = boss_kind == 0 ? -1.0 : 1.0;
	// Traveling highlights animate the painted plasma without rotating armor
	// through the core. Black flows inward, white radiates outward.
	float flow = 0.5+0.5*sin(angle*3.0 + radius*62.0 - visual_time*direction*4.5);
	float core = 1.0-smoothstep(0.11,0.24,radius);
	art.rgb += energy*emissive*(0.12+flow*0.23+charging*0.25);
	art.rgb += energy*core*emissive*flow*0.32;
	// The white reactor breathes in blue-white radiative bands; the black
	// horizon remains black. A forge's molten heart swirls inside its casing.
	if (boss_kind == 1) {
		float wave=0.5+0.5*sin(radius*135.0-visual_time*4.0+sin(angle*3.0+visual_time)*0.5);
		art.rgb=mix(art.rgb,vec3(0.48,0.82,1.0)+vec3(0.52,0.18,0.0)*wave,flow_mask*0.58);
	} else if (boss_kind == 2) {
		float furnace=0.5+0.5*sin(angle*3.0+radius*118.0-visual_time*4.7);
		art.rgb=mix(art.rgb,vec3(1.0,0.26+furnace*0.56,0.045+furnace*0.3),flow_mask*0.46);
	}
	// A soft reflection moves over the existing bevels; it never replaces the
	// baked material lighting, and leaves the black event horizon truly dark.
	float reflection = pow(max(0.0,1.0-abs(UV.x+UV.y*0.3-(0.7+sin(visual_time*0.37)*0.25))*5.0),12.0);
	float metal = (1.0-clamp(emissive*2.0,0.0,1.0))*smoothstep(0.10,0.55,length(art.rgb));
	art.rgb += vec3(0.08,0.10,0.13)*reflection*metal;
	art = structural_damage(art, UV, energy);
	COLOR = art * vertex_tint;
}
