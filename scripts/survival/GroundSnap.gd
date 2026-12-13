class_name GroundSnap
extends Node3D

@export var y_offset: float = -0.02
@export var snap_on_start: bool = true

var _snapped: bool = false

func _physics_process(_delta: float) -> void:
	if _snapped or not snap_on_start or Engine.is_editor_hint():
		set_physics_process(false)
		return
	_snapped = true
	set_physics_process(false)
	GroundSnap.snap_node_to_terrain(self, y_offset)

static func snap_node_to_terrain(node: Node3D, offset_y: float = 0.0) -> void:
	if not node or not node.is_inside_tree():
		return
	var space := node.get_world_3d().direct_space_state
	if not space:
		return

	var exclude_rids: Array[RID] = []
	_collect_rids(node, exclude_rids)

	var origin: Vector3 = node.global_position
	for _attempt in range(5):
		var query := PhysicsRayQueryParameters3D.create(
			Vector3(origin.x, origin.y + 45.0, origin.z),
			Vector3(origin.x, origin.y - 90.0, origin.z)
		)
		query.collide_with_areas = false
		query.collide_with_bodies = true
		query.exclude = exclude_rids

		var hit: Dictionary = space.intersect_ray(query)
		if hit.is_empty():
			return
		var col: Object = hit.get("collider")
		if col is Node and (col.name == "InvisibleWalls" or (col.get_parent() and col.get_parent().name == "InvisibleWalls")):
			if col is CollisionObject3D:
				exclude_rids.append(col.get_rid())
			continue
		var pos: Vector3 = node.global_position
		pos.y = hit.position.y + offset_y
		node.global_position = pos
		return

static func _collect_rids(n: Node, out_rids: Array[RID]) -> void:
	if n is CollisionObject3D:
		out_rids.append(n.get_rid())
	for c in n.get_children():
		_collect_rids(c, out_rids)
