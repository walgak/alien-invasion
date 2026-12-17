shader_type canvas_item;
render_mode unshaded;
// Base stars remain behind gas and planets, with extremely slow parallax.
// A minority softly twinkle; the completed sky is then optically refracted.
uniform vec2 arena_size = vec2(540.0,960.0);
uniform float visual_time = 0.0;
uniform float camera_pan = 0.0;
float hash21(vec2 p) {
	// Match the sky's integer mixing so shared cells stay stable on mobile GPUs.
	uvec2 cell = uvec2(ivec2(round(p * 1024.0)));
	uint value = cell.x * 1597334677u ^ cell.y * 3812015801u;
	value = (value ^ (value >> 16u)) * 2146121005u;
	value = (value ^ (value >> 15u)) * 2221713035u;
	value = value ^ (value >> 16u);
	return float(value & 16777215u) / 16777216.0;
}
vec3 stars(vec2 p,float spacing,float seed) {
	vec2 grid=p/spacing, cell=floor(grid);
	float chance=hash21(cell+seed);
	vec2 offset=vec2(hash21(cell+seed+9.1),hash21(cell+seed+38.4));
	vec2 delta=(fract(grid)-mix(vec2(0.16),vec2(0.84),offset))*spacing;
	float size=mix(0.40,0.88,chance), d=dot(delta,delta);
	float core=exp(-d/(size*size)), halo=exp(-d/(size*size*11.0))*0.09;
	float twinkle=1.0;
	// Independent selection keeps roughly 70% of the stars perfectly steady.
	// Each chosen star gently dims and returns over about 2–6 seconds, with
	// drifting phase and strength so successive pulses do not look mechanical.
	if (hash21(cell+seed+67.3)>0.70) {
		float period=mix(2.4,5.6,hash21(cell+seed+91.8));
		float phase=hash21(cell+seed+117.6)*6.283185;
		float drift=0.35*sin(visual_time*0.37+phase*1.73);
		float pulse=0.5+0.5*sin(visual_time*6.283185/period+phase+drift);
		float strength=0.80+0.20*sin(visual_time*0.59+phase*2.31);
		twinkle=0.38+0.80*pulse*strength;
	}
	return mix(vec3(0.36,0.60,0.92),vec3(0.93,0.86,0.73),offset.x)*(core+halo)*twinkle*step(0.42,chance);
}
void fragment() {
	vec2 p=UV*arena_size+vec2(camera_pan,0.0);
	vec3 sky=vec3(0.004,0.009,0.017);
	// A very broad blue ambient lift prevents the void from feeling like a
	// flat solid fill while keeping every star a distinct distant point.
	vec2 center=(UV-vec2(0.50,0.36))*vec2(1.0,0.65);
	sky+=vec3(0.003,0.007,0.012)*exp(-dot(center,center)*4.0);
	sky+=stars(p-vec2(0.0,visual_time*0.12),62.0,11.7)*0.72;
	sky+=stars(p-vec2(19.0,visual_time*0.20),141.0,82.1)*0.70;
	COLOR=vec4(sky,1.0);
}
