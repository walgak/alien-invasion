shader_type canvas_item;
render_mode unshaded;

// Twelve painted features share two 2x3 atlases. A half-texel inset alone can
// catch a neighbour on mobile; clamp farther inside each cell and fade its edge.
uniform sampler2D atlas : filter_linear, repeat_disable;
uniform vec4 cell = vec4(0.0, 0.0, 0.5, 0.33333333);
uniform float opacity = 0.0;
uniform float brightness = 0.78;
uniform float hue_cos = 1.0;
uniform float hue_sin = 0.0;

void fragment() {
	vec2 inset = vec2(1.5) / vec2(textureSize(atlas, 0));
	vec2 at = clamp(cell.xy + UV * cell.zw, cell.xy + inset, cell.xy + cell.zw - inset);
	vec4 art = texture(atlas, at);
	float edge = min(min(UV.x, UV.y), min(1.0 - UV.x, 1.0 - UV.y));
	float coverage = smoothstep(0.0, 0.018, edge);
	// The CPU supplies a small fixed hue rotation for each appearance. Gas,
	// shattered worlds and debris retain their authored detail and dark cores.
	vec3 axis = vec3(0.57735027);
	vec3 tinted = art.rgb * hue_cos + cross(axis, art.rgb) * hue_sin;
	tinted += axis * dot(axis, art.rgb) * (1.0 - hue_cos);
	// A shared photographic grade ties the varied authored features to the sky.
	// Preserve coloured light in the landmarks, while pushing bright backgrounds
	// and smoky midtones below the flight plane.
	float luminance = dot(tinted,vec3(0.2126,0.7152,0.0722));
	tinted = mix(vec3(luminance),tinted,0.64);
	tinted = max(tinted-vec3(0.008),vec3(0.0));
	tinted = tinted/(vec3(0.90)+tinted*0.48);
	tinted *= vec3(0.78,0.87,0.98);
	COLOR = vec4(tinted*brightness,art.a*opacity*coverage);
}
