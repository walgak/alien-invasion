shader_type canvas_item;
void fragment() {
	vec4 art = texture(TEXTURE,UV)*COLOR;
	float heat = smoothstep(0.03,0.5,max(0.0,art.r-art.b*1.3));
	float light = max(max(art.r,art.g),art.b);
	art.rgb = mix(art.rgb,vec3(0.22,0.82,1.0)*light,heat);
	COLOR = art;
}
