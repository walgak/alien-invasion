shader_type canvas_item;
render_mode unshaded;
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;
uniform vec2 extent = vec2(180.0,64.0);
uniform float clock = 0.0;
uniform float light_mode = 0.0;
uniform float card = 0.0;
const float MARGIN = 26.0;

void fragment() {
    vec2 p = (UV-0.5)*(extent+vec2(MARGIN*2.0));
    float radius = mix(min(extent.y*0.40,27.0),19.0,card);
    vec2 core = extent*0.5-vec2(radius);
    vec2 q = abs(p)-core;
    float d = length(max(q,0.0))+min(max(q.x,q.y),0.0)-radius;
    vec2 normal = normalize(p-clamp(p,-core,core)+vec2(0.0001));
    // Positive signed distance is outside the capsule. Travel away from its
    // boundary, then dissolve without changing the face or its hit rectangle.
    float exterior = smoothstep(0.6,2.0,d)*(1.0-smoothstep(18.0,MARGIN,d));
    float phase = d*0.58-clock*3.6;
    float wave = sin(phase);
    float crest = pow(0.5+0.5*wave,9.0);
    vec2 offset = normal*wave*2.2*exterior*SCREEN_PIXEL_SIZE;
    vec3 behind = texture(screen_texture,SCREEN_UV+offset).rgb;
    vec3 glint = mix(vec3(0.23,0.50,0.56),vec3(0.60,0.83,0.88),light_mode);
    COLOR = vec4(behind+glint*crest*0.055,exterior*0.70);
}
