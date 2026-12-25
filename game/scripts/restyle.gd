class_name Restyle
extends RefCounted
## The restyle pass (Art Directive, Task 2): tint imported mesh trees toward
## the warm pastel palette so stock asset colors stop fighting the look.
##
## PRINCIPLE: textures survive, colors shift. The restyle NEVER replaces a
## textured material with a flat color. For each MeshInstance3D:
##   - If the mesh carries a textured material (Kenney GLB, KayKit GLB),
##     clone the existing StandardMaterial3D and gently tint its albedo
##     toward the palette role. The albedo_texture is preserved untouched,
##     so faces, hair, clothing detail, and surface detail all survive.
##   - If the mesh is flat/untextured (Quaternius OBJ with plain-color MTL),
##     apply a full role material from the MaterialLibrary.
##
## The tint is intentionally gentle (0.3 toward the role) so a textured
## asset keeps its character while still reading toward the warm pastel
## palette. A flat white blob is never the intended outcome.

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
##
## If the mesh has a textured material on any surface, clone it and tint
## the albedo toward the palette role (keeping the texture). If the mesh
## is flat/untextured, apply the role material directly.
static func restyle_mesh(mesh: MeshInstance3D, palette: Palette, role_name: String) -> void:
	if mesh.mesh == null:
		return
	var target: Color = palette.role(role_name)

	# Try to find a textured material on any surface to preserve it.
	var surface_count := mesh.mesh.get_surface_count()
	for i in surface_count:
		var existing: Material = mesh.mesh.get_surface_material(i)
		if existing is StandardMaterial3D:
			var std := existing as StandardMaterial3D
			if std.albedo_texture != null:
				# Has a texture: clone the material, tint the albedo toward
				# the palette role, keep the texture. 0.3 is gentle so the
				# original detail and color character survive.
				var tinted := std.duplicate() as StandardMaterial3D
				var albedo := tinted.albedo_color
				if albedo == Color.WHITE or albedo.is_equal_approx(Color.WHITE):
					tinted.albedo_color = target
				else:
					tinted.albedo_color = albedo.lerp(target, 0.3)
				mesh.material_override = tinted
				return

	# No textured material found: apply the flat role material. This is the
	# correct path for untextured OBJs with plain-color MTLs.
	mesh.material_override = MaterialLibrary.by_role(palette, role_name)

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
