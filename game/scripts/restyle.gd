class_name Restyle
extends RefCounted
## The restyle pass (Art Directive, Task 2): tint imported mesh trees toward
## the warm pastel palette so stock asset colors stop fighting the look.
##
## PRINCIPLE: textures survive, colors shift. The restyle NEVER replaces a
## textured material with a flat color. For each MeshInstance3D surface:
##   - If the surface carries a textured material (Kenney GLB, KayKit GLB
##     with body/hair/clothes surfaces), clone the existing StandardMaterial3D
##     and gently tint its albedo toward the palette role. The albedo_texture
##     is preserved untouched, so faces, hair, clothing detail, and surface
##     detail all survive. Tinted materials are set per-surface so
##     multi-material meshes keep each surface's own look.
##   - If the surface is flat/untextured (Quaternius OBJ with plain-color
##     MTL), the same gentle tint is applied to its albedo.
##   - If the mesh has no StandardMaterial3D surfaces at all, a flat role
##     material is applied as a fallback.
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
## For each surface: if it is a StandardMaterial3D, clone it, tint its albedo
## toward the palette role (keeping any albedo_texture), and set it as a
## per-surface override so multi-material meshes keep each surface distinct.
## Only when the mesh has no StandardMaterial3D surfaces at all does a single
## flat role material get applied as a fallback.
static func restyle_mesh(mesh: MeshInstance3D, palette: Palette, role_name: String) -> void:
	if mesh.mesh == null:
		return
	var target: Color = palette.role(role_name)

	var surface_count := mesh.mesh.get_surface_count()
	var applied_any := false
	for i in surface_count:
		var existing: Material = mesh.mesh.surface_get_material(i)
		if existing is StandardMaterial3D:
			var std := existing as StandardMaterial3D
			var tinted := std.duplicate() as StandardMaterial3D
			var albedo := tinted.albedo_color
			if albedo.is_equal_approx(Color.WHITE):
				# White base reads as the role color while the texture detail
				# on top still shows through.
				tinted.albedo_color = target
			else:
				# Gentle tint: keeps original color character, shifts toward
				# the warm pastel palette. The albedo_texture is preserved.
				tinted.albedo_color = albedo.lerp(target, 0.3)
			mesh.set_surface_override_material(i, tinted)
			applied_any = true

	# If the mesh had no StandardMaterial3D surfaces at all (bare primitive
	# or an OBJ that imported without per-surface materials), fall back to a
	# single flat role material override. Textured meshes are never collapsed.
	if not applied_any:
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
