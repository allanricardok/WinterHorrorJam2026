@tool
extends Node3D

@export_group("Mapas de Entrada")
@export var heightmap_texture: Texture2D
@export var zones_mask_texture: Texture2D

@export_group("Dimensões (Escala 1200m)")
@export var terrain_size: Vector2 = Vector2(1200.0, 1200.0)
@export var max_height: float = 60.0
@export_range(1, 16) var resolution_step: int = 4

@export_group("Terraplanagem das Zonas")
@export_range(0.0, 1.0) var road_flatten_strength: float = 0.85
@export_range(0.0, 1.0) var town_flatten_strength: float = 0.90
@export_range(1, 8) var smoothing_radius: int = 3

@export_group("Estética PS1 & Cache")
@export var flat_shaded_ps1: bool = true
@export var terrain_material: Material:
	set(value):
		terrain_material = value
		if has_node("TerrainMesh"):
			$TerrainMesh.material_override = terrain_material

## Salva a malha em arquivo binário para não pesar o .tscn nem demorar no Play
@export_file("*.res") var baked_mesh_path: String = "res://terrain_baked_mesh.res"
@export_file("*.res") var baked_shape_path: String = "res://terrain_baked_shape.res"

@export_tool_button("Gerar e Salvar Terreno") var regen_btn = generate_terrain

func _ready() -> void:
	# Em jogo (fora do editor), NÃO gera nada em tempo real: usa o que já está na cena.
	if Engine.is_editor_hint() and not has_node("TerrainMesh") and heightmap_texture:
		generate_terrain()

func generate_terrain() -> void:
	if not heightmap_texture:
		push_warning("HeightmapTerrain: Defina a Heightmap Texture antes de gerar.")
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

	# Remove filhos antigos imediatamente no editor
	for child in get_children():
		remove_child(child)
		child.queue_free()

	var grid_w: int = cols + 1
	var grid_h: int = rows + 1
	var total_verts: int = grid_w * grid_h

	# 1. Amostra alturas e zonas
	var raw_heights := PackedFloat32Array()
	var zone_types := PackedByteArray()
	raw_heights.resize(total_verts)
	zone_types.resize(total_verts)

	var m_w: int = m_img.get_width() - 1 if m_img else 0
	var m_h: int = m_img.get_height() - 1 if m_img else 0

	for r in range(grid_h):
		var v: float = float(r) / float(rows)
		var hy: int = clampi(int(v * (height - 1)), 0, height - 1)
		var my: int = clampi(int(v * m_h), 0, m_h)

		for c in range(grid_w):
			var idx: int = r * grid_w + c
			var u: float = float(c) / float(cols)
			var hx: int = clampi(int(u * (width - 1)), 0, width - 1)
			raw_heights[idx] = h_img.get_pixel(hx, hy).r

			if m_img:
				var mx: int = clampi(int(u * m_w), 0, m_w)
				zone_types[idx] = _classify_mask_color(m_img.get_pixel(mx, my))
			else:
				zone_types[idx] = 0

	# 2. Terraplanagem rápida nas áreas de estrada e vila
	var final_heights: PackedFloat32Array = _process_playable_zones(raw_heights, zone_types, grid_w, grid_h)

	# 3. Constrói a malha visual
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var step_x: float = terrain_size.x / float(cols)
	var step_z: float = terrain_size.y / float(rows)
	var half_x: float = terrain_size.x * 0.5
	var half_z: float = terrain_size.y * 0.5

	for r in range(rows):
		var z0: float = r * step_z - half_z
		var z1: float = (r + 1) * step_z - half_z
		var v0: float = float(r) / float(rows)
		var v1: float = float(r + 1) / float(rows)

		for c in range(cols):
			var x0: float = c * step_x - half_x
			var x1: float = (c + 1) * step_x - half_x
			var u0: float = float(c) / float(cols)
			var u1: float = float(c + 1) / float(cols)

			var i00: int = r * grid_w + c
			var i10: int = i00 + 1
			var i01: int = (r + 1) * grid_w + c
			var i11: int = i01 + 1

			var p00 := Vector3(x0, final_heights[i00] * max_height, z0)
			var p10 := Vector3(x1, final_heights[i10] * max_height, z0)
			var p01 := Vector3(x0, final_heights[i01] * max_height, z1)
			var p11 := Vector3(x1, final_heights[i11] * max_height, z1)

			st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
			st.set_uv(Vector2(u1, v0)); st.add_vertex(p10)
			st.set_uv(Vector2(u0, v1)); st.add_vertex(p01)

			st.set_uv(Vector2(u1, v0)); st.add_vertex(p10)
			st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)
			st.set_uv(Vector2(u0, v1)); st.add_vertex(p01)

	if not flat_shaded_ps1:
		st.index()
	st.generate_normals()

	var mesh: ArrayMesh = st.commit()

	# 4. Cria colisão nativa HeightMapShape3D (carregamento instantâneo)
	var hm_shape := HeightMapShape3D.new()
	hm_shape.map_width = grid_w
	hm_shape.map_depth = grid_h
	var scaled_map_data := PackedFloat32Array()
	scaled_map_data.resize(total_verts)
	for i in range(total_verts):
		scaled_map_data[i] = final_heights[i] * max_height
	hm_shape.map_data = scaled_map_data

	# Salva em arquivos binários .res se estiver no editor
	if Engine.is_editor_hint():
		ResourceSaver.save(mesh, baked_mesh_path)
		ResourceSaver.save(hm_shape, baked_shape_path)
		mesh = load(baked_mesh_path)
		hm_shape = load(baked_shape_path)

	# Instancia nós na cena
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = "TerrainMesh"
	mesh_instance.mesh = mesh
	if terrain_material:
		mesh_instance.material_override = terrain_material
	add_child(mesh_instance)

	var static_body := StaticBody3D.new()
	static_body.name = "TerrainCollision"
	mesh_instance.add_child(static_body)

	var col_shape := CollisionShape3D.new()
	col_shape.name = "CollisionShape"
	col_shape.shape = hm_shape
	# HeightMapShape3D usa escala 1 unidade = 1 célula; ajustamos a escala para casar com terrain_size
	col_shape.scale = Vector3(step_x, 1.0, step_z)
	static_body.add_child(col_shape)

	if Engine.is_editor_hint() and get_tree().edited_scene_root:
		var root := get_tree().edited_scene_root
		mesh_instance.owner = root
		static_body.owner = root
		col_shape.owner = root

	print("Terreno gerado e salvo com sucesso! Vértices da grade: ", grid_w, "x", grid_h)

func _classify_mask_color(col: Color) -> int:
	var saturation: float = maxf(col.r, maxf(col.g, col.b)) - minf(col.r, minf(col.g, col.b))
	if saturation < 0.25:
		return 0
	if col.r > 0.65 and col.g >= 0.20 and col.g <= 0.68 and col.b < 0.35:
		return 1
	if col.r > 0.65 and col.g > 0.68 and col.b < 0.45:
		return 2
	return 0

func _process_playable_zones(heights: PackedFloat32Array, zones: PackedByteArray, w: int, h: int) -> PackedFloat32Array:
	var result := heights.duplicate()
	if not zones_mask_texture or (road_flatten_strength <= 0.0 and town_flatten_strength <= 0.0):
		return result

	var temp := result.duplicate()
	for pass_idx in range(2):
		for y in range(h):
			for x in range(w):
				var idx: int = y * w + x
				var z_type: int = zones[idx]
				if z_type == 0:
					continue

				var strength: float = road_flatten_strength if z_type == 1 else town_flatten_strength
				var rad: int = smoothing_radius if z_type == 2 else maxi(2, smoothing_radius - 1)

				var sum_h: float = 0.0
				var total_w: float = 0.0

				var y_min: int = maxi(0, y - rad)
				var y_max: int = mini(h - 1, y + rad)
				var x_min: int = maxi(0, x - rad)
				var x_max: int = mini(w - 1, x + rad)

				for ny in range(y_min, y_max + 1):
					var row_offset: int = ny * w
					for nx in range(x_min, x_max + 1):
						var n_idx: int = row_offset + nx
						var n_zone: int = zones[n_idx]
						var weight: float = 4.0 if n_zone == z_type else (2.0 if n_zone > 0 else 1.0)
						sum_h += temp[n_idx] * weight
						total_w += weight

				result[idx] = lerpf(temp[idx], sum_h / total_w, strength)
		temp = result.duplicate()

	return result
