@tool
extends Node3D

@export_group("Mapas de Entrada")
@export var heightmap_texture: Texture2D:
	set(value):
		heightmap_texture = value
		generate_terrain()

@export var zones_mask_texture: Texture2D:
	set(value):
		zones_mask_texture = value
		generate_terrain()

@export_group("Dimensões (Escala 1200m)")
@export var terrain_size: Vector2 = Vector2(1200.0, 1200.0):
	set(value):
		terrain_size = value
		generate_terrain()

@export var max_height: float = 65.0:
	set(value):
		max_height = value
		generate_terrain()

@export_range(1, 8) var resolution_step: int = 2:
	set(value):
		resolution_step = value
		generate_terrain()

@export_group("Terraplanagem das Zonas")
@export_range(0.0, 1.0) var road_flatten_strength: float = 0.85:
	set(value):
		road_flatten_strength = value
		generate_terrain()

@export_range(0.0, 1.0) var town_flatten_strength: float = 0.90:
	set(value):
		town_flatten_strength = value
		generate_terrain()

@export_range(1, 12) var smoothing_radius: int = 5:
	set(value):
		smoothing_radius = value
		generate_terrain()

@export_group("Estética PS1 & Visual")
@export var flat_shaded_ps1: bool = true:
	set(value):
		flat_shaded_ps1 = value
		generate_terrain()

@export var use_zone_vertex_colors: bool = true:
	set(value):
		use_zone_vertex_colors = value
		generate_terrain()

@export var terrain_material: Material:
	set(value):
		terrain_material = value
		if has_node("TerrainMesh"):
			$TerrainMesh.material_override = terrain_material

@export_tool_button("Regerar Terreno") var regen_btn = generate_terrain

func _ready() -> void:
	if not has_node("TerrainMesh"):
		generate_terrain()

func generate_terrain() -> void:
	if not heightmap_texture:
		return

	var h_img: Image = heightmap_texture.get_image()
	if not h_img:
		return
	if h_img.is_compressed():
		h_img.decompress()

	var m_img: Image = null
	if zones_mask_texture:
		m_img = zones_mask_texture.get_image()
		if m_img and m_img.is_compressed():
			m_img.decompress()

	var width: int = h_img.get_width()
	var height: int = h_img.get_height()

	var cols: int = floori(float(width - 1) / resolution_step)
	var rows: int = floori(float(height - 1) / resolution_step)
	if cols < 2 or rows < 2:
		return

	# Limpa nós anteriores
	for child in get_children():
		child.queue_free()

	# 1. Amostra a grade bruta de altitudes e identifica as zonas (0 = Selvagem, 1 = Estrada/Laranja, 2 = Vila/Amarelo)
	var raw_heights := PackedFloat32Array()
	var zone_types := PackedByteArray()
	raw_heights.resize((cols + 1) * (rows + 1))
	zone_types.resize((cols + 1) * (rows + 1))

	for r in range(rows + 1):
		for c in range(cols + 1):
			var idx: int = r * (cols + 1) + c
			var u: float = float(c) / float(cols)
			var v: float = float(r) / float(rows)

			var hx: int = clampi(int(u * (width - 1)), 0, width - 1)
			var hy: int = clampi(int(v * (height - 1)), 0, height - 1)
			raw_heights[idx] = h_img.get_pixel(hx, hy).r

			var z_type: int = 0
			if m_img:
				var mx: int = clampi(int(u * (m_img.get_width() - 1)), 0, m_img.get_width() - 1)
				var my: int = clampi(int(v * (m_img.get_height() - 1)), 0, m_img.get_height() - 1)
				var col: Color = m_img.get_pixel(mx, my)
				z_type = _classify_mask_color(col)
			zone_types[idx] = z_type

	# 2. Aplica terraplanagem e suavização direcionada nas áreas de Estrada e Vila
	var final_heights: PackedFloat32Array = _process_playable_zones(raw_heights, zone_types, cols + 1, rows + 1)

	# 3. Constrói a malha 3D
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var get_vertex = func(c: int, r: int) -> Vector3:
		var idx: int = r * (cols + 1) + c
		var pos_x: float = ((float(c) / cols) - 0.5) * terrain_size.x
		var pos_z: float = ((float(r) / rows) - 0.5) * terrain_size.y
		var pos_y: float = final_heights[idx] * max_height
		return Vector3(pos_x, pos_y, pos_z)

	var get_zone_color = func(c: int, r: int) -> Color:
		if not use_zone_vertex_colors:
			return Color.WHITE
		var idx: int = r * (cols + 1) + c
		var z: int = zone_types[idx]
		if z == 1:
			return Color(1.0, 0.0, 0.0) # Canal R = Estrada (Laranja)
		elif z == 2:
			return Color(0.0, 1.0, 0.0) # Canal G = Cidade/Vila (Amarelo)
		return Color(0.0, 0.0, 1.0)     # Canal B = Terreno Natural

	for r in range(rows):
		for c in range(cols):
			var v00: Vector3 = get_vertex.call(c, r)
			var v10: Vector3 = get_vertex.call(c + 1, r)
			var v01: Vector3 = get_vertex.call(c, r + 1)
			var v11: Vector3 = get_vertex.call(c + 1, r + 1)

			var uv00 := Vector2(float(c) / cols, float(r) / rows)
			var uv10 := Vector2(float(c + 1) / cols, float(r) / rows)
			var uv01 := Vector2(float(c) / cols, float(r + 1) / rows)
			var uv11 := Vector2(float(c + 1) / cols, float(r + 1) / rows)

			var c00: Color = get_zone_color.call(c, r)
			var c10: Color = get_zone_color.call(c + 1, r)
			var c01: Color = get_zone_color.call(c, r + 1)
			var c11: Color = get_zone_color.call(c + 1, r + 1)

			# Triângulo 1
			st.set_color(c00); st.set_uv(uv00); st.add_vertex(v00)
			st.set_color(c10); st.set_uv(uv10); st.add_vertex(v10)
			st.set_color(c01); st.set_uv(uv01); st.add_vertex(v01)

			# Triângulo 2
			st.set_color(c10); st.set_uv(uv10); st.add_vertex(v10)
			st.set_color(c11); st.set_uv(uv11); st.add_vertex(v11)
			st.set_color(c01); st.set_uv(uv01); st.add_vertex(v01)

	if not flat_shaded_ps1:
		st.index()
		st.generate_normals()
	else:
		st.generate_normals()

	var mesh: ArrayMesh = st.commit()

	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = "TerrainMesh"
	mesh_instance.mesh = mesh
	if terrain_material:
		mesh_instance.material_override = terrain_material
	add_child(mesh_instance)
	if Engine.is_editor_hint():
		mesh_instance.owner = get_tree().edited_scene_root

	# Colisão estática exata
	var static_body := StaticBody3D.new()
	static_body.name = "TerrainCollision"
	mesh_instance.add_child(static_body)

	var col_shape := CollisionShape3D.new()
	col_shape.name = "CollisionShape"
	col_shape.shape = mesh.create_trimesh_shape()
	static_body.add_child(col_shape)

	if Engine.is_editor_hint():
		static_body.owner = get_tree().edited_scene_root
		col_shape.owner = get_tree().edited_scene_root

func _classify_mask_color(col: Color) -> int:
	# Ignora pixels em escala de cinza (fundo do mapa)
	var saturation: float = maxf(col.r, maxf(col.g, col.b)) - minf(col.r, minf(col.g, col.b))
	if saturation < 0.25:
		return 0

	# Laranja (Estrada): Vermelho alto, Verde médio (0.25 a 0.68), Azul baixo
	if col.r > 0.65 and col.g >= 0.20 and col.g <= 0.68 and col.b < 0.35:
		return 1

	# Amarelo (Vilas/Cidades): Vermelho alto e Verde alto (> 0.68), Azul baixo
	if col.r > 0.65 and col.g > 0.68 and col.b < 0.45:
		return 2

	return 0

func _process_playable_zones(heights: PackedFloat32Array, zones: PackedByteArray, w: int, h: int) -> PackedFloat32Array:
	var result := heights.duplicate()
	if not zones_mask_texture or (road_flatten_strength <= 0.0 and town_flatten_strength <= 0.0):
		return result

	# Faz 2 passadas de suavização ponderada para criar rampas contínuas e platôs nas vilas
	var temp := result.duplicate()
	for pass_idx in range(2):
		for y in range(h):
			for x in range(w):
				var idx: int = y * w + x
				var z_type: int = zones[idx]
				if z_type == 0:
					continue

				var strength: float = road_flatten_strength if z_type == 1 else town_flatten_strength
				var rad: int = smoothing_radius if z_type == 2 else maxi(2, int(smoothing_radius * 0.7))

				var sum_h: float = 0.0
				var total_w: float = 0.0

				for dy in range(-rad, rad + 1):
					var ny: int = clampi(y + dy, 0, h - 1)
					for dx in range(-rad, rad + 1):
						var nx: int = clampi(x + dx, 0, w - 1)
						var n_idx: int = ny * w + nx
						var n_zone: int = zones[n_idx]

						# Dá muito mais peso a pontos que também são estrada ou vila para nivelar entre si
						var weight: float = 1.0
						if n_zone == z_type:
							weight = 4.0
						elif n_zone > 0:
							weight = 2.0

						sum_h += temp[n_idx] * weight
						total_w += weight

				var avg_h: float = sum_h / total_w
				result[idx] = lerpf(temp[idx], avg_h, strength)
		temp = result.duplicate()

	return result
