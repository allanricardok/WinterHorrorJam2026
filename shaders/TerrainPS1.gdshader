shader_type spatial;
render_mode diffuse_burley, specular_disabled;

// Máscaras de controle
uniform sampler2D zones_mask : source_color, filter_nearest;
uniform sampler2D blend_noise : filter_linear, repeat_enable;

// As 6 texturas do terreno (estilo PS1 com filter_nearest)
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

// Controles de intensidade das misturas
uniform float scorched_amount : hint_range(0.0, 1.0) = 0.35;
uniform float debris_in_town : hint_range(0.0, 1.0) = 0.65;
uniform vec3 nuclear_tint : source_color = vec3(0.88, 0.86, 0.78);

varying float world_slope;

void vertex() {
	world_slope = 1.0 - clamp(NORMAL.y, 0.0, 1.0);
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

	// Ruídos para quebra orgânica
	float n_macro = texture(blend_noise, UV * noise_scale).r;
	float n_micro = texture(blend_noise, UV * (noise_scale * 4.3)).g;

	// 1. Mistura os 2 tipos de gramado com neve suja
	float grass_mix = smoothstep(0.35, 0.65, n_macro + (world_slope * 0.4));
	vec3 base_ground = mix(col_grass1, col_grass2, grass_mix);

	// 2. Lê a máscara colorida (Laranja = Estrada, Amarelo = Cidade)
	vec3 mask = texture(zones_mask, UV).rgb;
	float sat = max(mask.r, max(mask.g, mask.b)) - min(mask.r, min(mask.g, mask.b));

	float is_road = 0.0;
	float is_town = 0.0;

	if (sat > 0.25) {
		if (mask.r > 0.65 && mask.g >= 0.20 && mask.g <= 0.68 && mask.b < 0.35) {
			is_road = 1.0;
		} else if (mask.r > 0.65 && mask.g > 0.68 && mask.b < 0.45) {
			is_town = 1.0;
		}
	}

	// 3. Área urbana (Calçada + Detritos de destruição)
	float debris_mask = smoothstep(1.0 - debris_in_town, 1.0, n_micro * 0.7 + n_macro * 0.5);
	vec3 urban_surface = mix(col_sidewalk, col_debris, debris_mask);

	// 4. Combina Terreno Natural + Cidade + Estrada
	vec3 final_albedo = base_ground;
	final_albedo = mix(final_albedo, urban_surface, is_town);
	final_albedo = mix(final_albedo, col_asphalt, is_road);

	// 5. Chão Queimado / Fuligem
	float scorch_mask = smoothstep(1.0 - scorched_amount, 1.0, n_micro * 0.8 + (is_road * 0.15));
	final_albedo = mix(final_albedo, col_scorched, scorch_mask * 0.75);

	ALBEDO = final_albedo * nuclear_tint;
	ROUGHNESS = 0.95;
}