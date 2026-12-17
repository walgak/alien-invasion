shader_type canvas_item;
render_mode unshaded;

// Blend only the supplied image's empty outer margins into the full-screen
// background. The authentic central studio wordmark remains unmodified.
void fragment() {
    // Remove the supplied dark navy paper while retaining the original mark.
    vec4 source = texture(TEXTURE, UV);
    float luminance = max(source.r, max(source.g, source.b));
    float coverage = smoothstep(0.12, 0.38, luminance);
    COLOR = vec4(source.rgb, source.a * coverage);
}
