shader_type spatial;
render_mode diffuse_burley, specular_disabled;

// Máscara com filter_linear e repeat_disable
uniform sampler2D zones_mask : source_color, filter_linear, repeat_disable;
uniform sampler2D blend_noise : filter_linear, repeat_enable;

// As 6 texturas mantêm filter_nearest para preservar o visual pixelado PS1
uniform sampler2D tex_snow_grass_1 : source_color, filter_nearest, repeat_enable;
uniform sampler2D tex_snow_grass_2 : source_color, filter_nearest, repeat_enable;
uniform sampler2D tex_asphalt      : source_color, filter_nearest, repeat_enable;
uniform sampler2D tex_sidewalk     : source_color, filter_nearest, repeat_enable;
uniform sampler2D tex_debris       : source_color, filter_nearest, repeat_enable;
uniform sampler2D tex_scorched     : source_color, filter_nearest, repeat_enable;

// Escala de repetição (Tiling)
uniform float grass_tiling = 180.0;
uniform float road_tiling = 240.0;
uniform float urban_tiling = 220.0;
uniform float noise_scale = 25.0;

// Controles de suavização e organicidade das bordas
uniform float edge_softness : hint_range(0.001, 0.02) = 0.0045;
uniform float edge_noise_warp : hint_range(0.0, 0.02) = 0.004;
uniform float scorched_amount : hint_range(0.0, 1.0) = 0.35;
uniform float debris_in_towns : hint_range(0.0, 1.0) = 0.65;
uniform vec3 nuclear_tint : source_color = vec3(0.88, 0.86, 0.78);

varying float world_slope;

void vertex() {
	world_slope = 1.0 - clamp(NORMAL.y, 0.0, 1.0);
}

// Classifica cada amostra da máscara de forma contínua
vec2 get_zone_weights(vec2 uv) {
	vec3 mask = texture(zones_mask, uv).rgb;
	float sat = max(mask.r, max(mask.g, mask.b)) - min(mask.r, min(mask.g, mask.b));
	float sat_factor = smoothstep(0.18, 0.38, sat);

	// Laranja (Estrada): verde baixo/médio
	float road = sat_factor * smoothstep(0.50, 0.75, mask.r) * (1.0 - smoothstep(0.52, 0.68, mask.g)) * (1.0 - smoothstep(0.25, 0.45, mask.b));
	// Amarelo (Cidade/Vila): vermelho e verde altos
	float town = sat_factor * smoothstep(0.50, 0.75, mask.r) * smoothstep(0.58, 0.72, mask.g) * (1.0 - smoothstep(0.30, 0.50, mask.b));

	return vec2(road, town);
}

// Mistura duas texturas usando o brilho/profundidade para preencher rachaduras primeiro
vec3 height_blend(vec3 tex_base, vec3 tex_top, float mask, float contrast) {
	float h_base = dot(tex_base, vec3(0.333));
	float h_top  = dot(tex_top, vec3(0.333));
	float blend = clamp((mask * 2.0 - 1.0) + (h_top - h_base) * contrast + 0.5, 0.0, 1.0);
	return mix(tex_base, tex_top, smoothstep(0.0, 1.0, blend));
}

void fragment() {
	vec2 uv_grass = UV * grass_tiling;
	vec2 uv_road  = UV * road_tiling;
	vec2 uv_urban = UV * urban_tiling;

	// Amostra as 6 texturas
	vec3 col_grass1   = texture(tex_snow_grass_1, uv_grass).rgb;
	vec3 col_grass2   = texture(tex_snow_grass_2, uv_grass * 0.85).rgb;
	vec3 col_asphalt  = texture(tex_asphalt, uv_road).rgb;
	vec3 col_sidewalk = texture(tex_sidewalk, uv_urban).rgb;
	vec3 col_debris   = texture(tex_debris, uv_urban * 1.2).rgb;
	vec3 col_scorched = texture(tex_scorched, uv_grass * 1.1).rgb;

	// Ruídos em duas escalas
	vec2 noise_sample = texture(blend_noise, UV * noise_scale).rg;
	float n_macro = noise_sample.r;
	float n_micro = texture(blend_noise, UV * (noise_scale * 4.3)).g;

	// 1. Mistura natural dos 2 tipos de gramado com neve suja
	float grass_mix = smoothstep(0.30, 0.70, n_macro + (world_slope * 0.35));
	vec3 base_ground = height_blend(col_grass1, col_grass2, grass_mix, 0.45);

	// 2. Distorce levemente a UV da máscara com ruído para quebrar linhas retas artificiais
	vec2 warp = (vec2(n_macro, n_micro) - 0.5) * edge_noise_warp;
	vec2 warped_uv = clamp(UV + warp, vec2(0.001), vec2(0.999));

	// Amostragem em cruz (9 pontos) para suavizar e arredondar os cantos
	vec2 w_center = get_zone_weights(warped_uv);
	vec2 w_n  = get_zone_weights(warped_uv + vec2(0.0, -edge_softness));
	vec2 w_s  = get_zone_weights(warped_uv + vec2(0.0,  edge_softness));
	vec2 w_e  = get_zone_weights(warped_uv + vec2( edge_softness, 0.0));
	vec2 w_w  = get_zone_weights(warped_uv + vec2(-edge_softness, 0.0));
	vec2 w_ne = get_zone_weights(warped_uv + vec2( edge_softness, -edge_softness) * 0.7);
	vec2 w_nw = get_zone_weights(warped_uv + vec2(-edge_softness, -edge_softness) * 0.7);
	vec2 w_se = get_zone_weights(warped_uv + vec2( edge_softness,  edge_softness) * 0.7);
	vec2 w_sw = get_zone_weights(warped_uv + vec2(-edge_softness,  edge_softness) * 0.7);

	vec2 smooth_weights = (w_center * 2.0 + w_n + w_s + w_e + w_w + w_ne + w_nw + w_se + w_sw) / 10.0;
	float is_road = smoothstep(0.15, 0.85, smooth_weights.x);
	float is_town = smoothstep(0.15, 0.85, smooth_weights.y);

	// 3. Área urbana (Calçada + Detritos misturados por relevo)
	float debris_mask = smoothstep(1.0 - debris_in_towns, 1.0, n_micro * 0.65 + n_macro * 0.55);
	vec3 urban_surface = height_blend(col_sidewalk, col_debris, debris_mask, 0.6);

	// 4. Combina Terreno Natural -> Cidade -> Estrada usando height_blend nas bordas
	vec3 final_albedo = base_ground;
	final_albedo = height_blend(final_albedo, urban_surface, is_town, 0.55);
	final_albedo = height_blend(final_albedo, col_asphalt, is_road, 0.65);

	// 5. Chão Queimado / Fuligem nas crateras e bordas
	float scorch_mask = smoothstep(1.0 - scorched_amount, 1.0, n_micro * 0.8 + (is_road * 0.12));
	final_albedo = height_blend(final_albedo, col_scorched, scorch_mask * 0.75, 0.5);

	ALBEDO = final_albedo * nuclear_tint;
	ROUGHNESS = 0.95;
}