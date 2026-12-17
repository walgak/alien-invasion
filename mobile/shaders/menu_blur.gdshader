shader_type canvas_item;
render_mode unshaded;
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float amount = 0.0;
void fragment() {
    vec3 blurred = textureLod(screen_texture,SCREEN_UV,amount*3.8).rgb;
    COLOR = vec4(blurred * mix(1.0,0.55,amount),amount);
}
