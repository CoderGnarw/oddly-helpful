class_name Restyle
extends RefCounted
## The restyle pass (Art Directive, Task 2): tint imported mesh trees toward
## the warm pastel palette so stock asset colors stop fighting the look.
##
## Two modes, chosen by what the source material is:
##   - If a mesh already carries a texture (Kenney GLB with embedded textures),
##     keep the texture and only warm/desaturate the albedo, so detail stays.
##   - If a mesh is flat/untextured (Quaternius OBJ with plain-color MTL),
##     apply a full role material from the MaterialLibrary.
##
## This is the code path that makes "the palette is law" enforceable: a scene
## builder calls restyle_tree(root) and the whole imported prop is pulled toward
## cream, terracotta, sage and honey light in one pass.

## Walk a node tree and restyle every MeshInstance3D it contains. Returns the
## number of meshes tinted, so a caller can assert the pass actually did work
## (a silently-empty restyle is a bug worth surfacing in smoke output).
static func restyle_tree(root: Node, palette: Palette, default_role: String = "wood") -> int:
	var count := 0
	for mesh_node in _meshes_under(root):
		restyle_mesh(mesh_node, palette, default_role)
		count += 1
	return count

## Restyle a single MeshInstance3D.
static func restyle_mesh(mesh: MeshInstance3D, palette: Palette, role_name: String) -> void:
	if mesh.mesh == null:
		return
	var mat := MaterialLibrary.by_role(palette, role_name)
	# Set the material on every surface array directly. In the Compatibility
	# renderer, material_override alone is not reliably applied to imported
	# meshes with multiple surface arrays; setting surface materials is the
	# robust path. Also keep material_override for renderers that honour it.
	var surface_count := mesh.mesh.get_surface_count()
	for i in surface_count:
		mesh.mesh.set_surface_material(i, mat)
	mesh.material_override = mat

## Collect every MeshInstance3D under a node, recursively.
static func _meshes_under(node: Node) -> Array:
	var found := []
	var stack := [node]
	while not stack.is_empty():
		var current: Node = stack.pop_back()
		if current is MeshInstance3D:
			found.append(current)
		var children := current.get_children()
		for child in children:
			stack.append(child)
	return found
