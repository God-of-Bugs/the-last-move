extends StaticBody3D

@export var floor_path: NodePath = ^"../Floor"
@export var wall_height := 20.0
@export var wall_thickness := 2.0
@export var inset := 0.3   # border floor ke kinare se thoda andar


func _ready() -> void:
	var floor_node := get_node_or_null(floor_path)
	if floor_node == null:
		push_error("Floor nahi mila: " + str(floor_path))
		return

	var bounds := _floor_bounds(floor_node)
	if bounds.size == Vector3.ZERO:
		push_error("Floor mein CollisionShape3D ya uska Shape nahi mila")
		return

	print("Floor bounds: ", bounds)
	_build_walls(bounds)


func _floor_bounds(floor_node: Node) -> AABB:
	for child in floor_node.get_children():
		var cs := child as CollisionShape3D
		if cs and cs.shape:
			var local_box: AABB = cs.shape.get_debug_mesh().get_aabb()
			return cs.global_transform * local_box
	return AABB()


func _build_walls(b: AABB) -> void:
	var c := b.get_center()
	var hx := b.size.x * 0.5 - inset
	var hz := b.size.z * 0.5 - inset
	var t := wall_thickness
	var y := wall_height * 0.5
	var span_x := hx * 2.0 + t * 2.0
	var span_z := hz * 2.0 + t * 2.0

	_add_wall(Vector3(span_x, wall_height, t), Vector3(c.x, y, c.z - hz - t * 0.5))  # north
	_add_wall(Vector3(span_x, wall_height, t), Vector3(c.x, y, c.z + hz + t * 0.5))  # south
	_add_wall(Vector3(t, wall_height, span_z), Vector3(c.x + hx + t * 0.5, y, c.z))  # east
	_add_wall(Vector3(t, wall_height, span_z), Vector3(c.x - hx - t * 0.5, y, c.z))  # west


func _add_wall(size: Vector3, pos: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	cs.position = pos
	add_child(cs)
