// PSX surface shader: vertex snapping (jitter), nearest-filtered textures, colour banding.
// Psx.apply() puts it on every mesh and copies over the model's own texture.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled;
uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_enable, hint_default_white;
uniform sampler2D glow_tex : source_color, filter_nearest, hint_default_black;
uniform float glow_strength = 0.0;
uniform vec4 tint : source_color = vec4(1.0);
uniform bool jitter = true;
uniform float snap_resolution = 160.0; // lower = wobblier vertices
uniform float colour_depth = 32.0;     // 32 levels per channel = 15-bit colour
uniform float alpha_clip = 0.0;
void vertex() {
	if (jitter) {
		vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
		vec2 res = vec2(snap_resolution, snap_resolution * 0.75);
		clip.xy = floor(clip.xy / clip.w * res + 0.5) / res * clip.w;
		POSITION = clip;
	}
}
void fragment() {
	vec4 c = texture(albedo_tex, UV) * tint;
	if (c.a < alpha_clip) { discard; }
	ALBEDO = floor(c.rgb * colour_depth) / colour_depth;
	EMISSION = texture(glow_tex, UV).rgb * glow_strength;
}
