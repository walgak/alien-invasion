shader_type canvas_item;
render_mode unshaded;
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform vec2 extent = vec2(180.0,64.0);
uniform float clock = 0.0;
uniform float hovered = 0.0;
uniform float light_mode = 0.0;
uniform float accent = 0.0;
uniform float locked = 0.0;
uniform float card = 0.0;
void fragment() {
    vec2 p = (UV-0.5)*extent;
    float radius = mix(min(extent.y*0.40,27.0),19.0,card);
    vec2 q = abs(p)-(extent*0.5-vec2(radius));
    float d = length(max(q,0.0))+min(max(q.x,q.y),0.0)-radius;
    float coverage = 1.0-smoothstep(-1.0,1.0,d);
    float rim = exp(-abs(d+1.1)*0.9);
    vec2 normal = normalize(p+vec2(0.001));
    vec2 offset = normal*rim*(4.5+hovered*2.0)*SCREEN_PIXEL_SIZE;
    // Keep the lens itself calm. The separate exterior surface carries waves.
    vec3 behind = textureLod(screen_texture,SCREEN_UV+offset,0.7).rgb;
    float shine = pow(max(0.0,dot(normal,normalize(vec2(-0.6,-0.8)))),6.0);
    float top_light = smoothstep(1.0,0.0,UV.y);
    vec3 color = behind*0.24 + vec3(0.024,0.047,0.066)+top_light*vec3(0.024,0.044,0.055);
    color += vec3(0.035,0.10,0.12)*(hovered*0.6+accent*0.55);
    color += rim*(vec3(0.23,0.43,0.48)*0.30+vec3(0.64,0.84,0.88)*shine*0.38);
    color = mix(color,color*0.60,locked);
    vec3 pearl = mix(behind,vec3(0.83,0.91,0.94),0.90)+rim*shine*0.10;
    // Refraction already supplies the transparent appearance. Full coverage
    // prevents a neighboring exterior wave leaking through this button face.
    COLOR=vec4(mix(color,pearl,light_mode),coverage);
}
