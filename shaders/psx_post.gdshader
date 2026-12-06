// Full-screen PSX post effect: 4x4 ordered (Bayer) dithering + colour quantising.
// The game renders at 320x240 (Project Settings > Display > Window) and is scaled up with nearest filtering.
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform bool enabled = true;
uniform float levels = 24.0;   // colour steps per channel
uniform float strength = 1.0;  // dither amount
uniform float vignette = 0.35;
const float BAYER[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
void fragment() {
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	if (enabled) {
		int px = int(mod(FRAGCOORD.x, 4.0));
		int py = int(mod(FRAGCOORD.y, 4.0));
		float d = (BAYER[py * 4 + px] / 16.0 - 0.5) * strength;
		c = floor(c * levels + d + 0.5) / levels;
	}
	vec2 v = SCREEN_UV - 0.5;
	c *= 1.0 - dot(v, v) * vignette * 2.0;
	COLOR = vec4(c, 1.0);
}
