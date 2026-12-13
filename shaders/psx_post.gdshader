// Full-screen Threads (2027) post-processing pipeline:
// PS1 4x4 Bayer dithering + colour quantising, 16mm film grain + gate weave,
// hypothermia frost vignette, and radiation chromatic aberration + radial tunnel blur.
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform bool enabled = true;
uniform float levels = 24.0;
uniform float strength = 0.85;
uniform float vignette = 0.35;

// 16mm Kodak Ektachrome documentary pass
uniform float grain_strength : hint_range(0.0, 0.25) = 0.055;
uniform float gate_weave_strength : hint_range(0.0, 0.01) = 0.0012;

// Embodied somatic feedback (driven by SurvivalStats)
uniform float frost_intensity : hint_range(0.0, 1.0) = 0.0;
uniform float radiation_intensity : hint_range(0.0, 1.0) = 0.0;

const float BAYER[16] = float[16](
	0.0, 8.0, 2.0, 10.0,
	12.0, 4.0, 14.0, 6.0,
	3.0, 11.0, 1.0, 9.0,
	15.0, 7.0, 13.0, 5.0
);

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	// Subtle 16mm gate weave (quantised to ~18fps film feel)
	float frame_t = floor(TIME * 18.0);
	vec2 weave = vec2(
		sin(frame_t * 1.7) * gate_weave_strength,
		cos(frame_t * 2.3) * gate_weave_strength * 0.7
	);
	vec2 uv = clamp(SCREEN_UV + weave, vec2(0.001), vec2(0.999));
	vec2 centered = uv - 0.5;
	float dist = length(centered);

	vec3 c;
	if (radiation_intensity > 0.01) {
		// Chromatic aberration + 4-tap radial tunnel blur at periphery
		float ca = radiation_intensity * 0.009 * dist;
		vec2 dir = normalize(centered + vec2(0.0001));
		float r = texture(screen_tex, clamp(uv + dir * ca, vec2(0.001), vec2(0.999))).r;
		float g = texture(screen_tex, uv).g;
		float b = texture(screen_tex, clamp(uv - dir * ca, vec2(0.001), vec2(0.999))).b;
		c = vec3(r, g, b);

		float blur_amt = radiation_intensity * smoothstep(0.18, 0.72, dist) * 0.014;
		if (blur_amt > 0.0005) {
			vec3 acc = c * 0.4;
			acc += texture(screen_tex, clamp(uv - dir * blur_amt, vec2(0.001), vec2(0.999))).rgb * 0.3;
			acc += texture(screen_tex, clamp(uv - dir * blur_amt * 2.0, vec2(0.001), vec2(0.999))).rgb * 0.2;
			acc += texture(screen_tex, clamp(uv + dir * blur_amt, vec2(0.001), vec2(0.999))).rgb * 0.1;
			c = acc;
		}
	} else {
		c = texture(screen_tex, uv).rgb;
	}

	// Hypothermia peripheral frost vignette
	if (frost_intensity > 0.01) {
		float frost_noise = hash12(floor(uv * 160.0));
		float edge = smoothstep(0.68 - frost_intensity * 0.38, 0.78, dist + frost_noise * 0.08 * frost_intensity);
		vec3 frost_col = vec3(0.62, 0.72, 0.78);
		c = mix(c, frost_col, clamp(edge * frost_intensity * 0.82, 0.0, 0.85));
		// Slight cold desaturation across frame
		float luma = dot(c, vec3(0.299, 0.587, 0.114));
		c = mix(c, vec3(luma * 0.92, luma * 0.96, luma * 1.04), frost_intensity * 0.3);
	}

	// 16mm film grain
	float grain = (hash12(FRAGCOORD.xy + vec2(frame_t * 17.0, frame_t * 31.0)) - 0.5) * grain_strength;
	c += vec3(grain);

	// PS1 4x4 ordered Bayer dithering + colour quantisation
	if (enabled) {
		int px = int(mod(FRAGCOORD.x, 4.0));
		int py = int(mod(FRAGCOORD.y, 4.0));
		float d = (BAYER[py * 4 + px] / 16.0 - 0.5) * strength;
		c = floor(c * levels + d + 0.5) / levels;
	}

	// Documentary vignette (intensifies slightly under radiation tunnel vision)
	float vig = vignette + radiation_intensity * 0.45;
	c *= clamp(1.0 - dot(centered, centered) * vig * 2.0, 0.0, 1.0);

	COLOR = vec4(clamp(c, 0.0, 1.0), 1.0);
}
