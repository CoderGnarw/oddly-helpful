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
##     detail all survive.
##   - If the surface is flat/untextured (Quaternius OBJ with plain-color
##     MTL), the same gentle tint is applied to its albedo.
##   - If the mesh has no StandardMaterial3D surfaces at all, a flat role
##     material is applied as a fallback via material_override.
##
## Materials are set on the Mesh resource itself (surface_set_material), not
## as instance-level overrides, because the Compatibility renderer honors
## mesh-level surface materials but drops instance surface-override materials
## in a windowed capture. This keeps textures and per-surface materials
## intact while ensuring the tint actually renders.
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
## For each surface of the mesh: if it is a StandardMaterial3D, clone it,
## tint its albedo toward the palette role (keeping any albedo_texture), and
## set it back on the mesh via surface_set_material so the renderer applies
## it. Only when the mesh has no StandardMaterial3D surfaces at all does a
## single flat role material get applied as a material_override fallback.
static func restyle_mesh(mesh: MeshInstance3D, palette: Palette, role_name: String) -> void:
	if mesh.mesh == null:
		return
	var target: Color = palette.role(role_name)

	# Mesh-level surface materials (surface_set_material) are honored by the
	# Compatibility renderer, unlike instance-level surface overrides. For
	# ArrayMesh (GLB/OBJ) we tint each surface's own material in place.
	if mesh.mesh is ArrayMesh:
		var array_mesh: ArrayMesh = mesh.mesh as ArrayMesh
		var surface_count := array_mesh.get_surface_count()
		var applied_any := false
		for i in surface_count:
			var existing: Material = array_mesh.surface_get_material(i)
			if existing is StandardMaterial3D:
				var std := existing as StandardMaterial3D
				var tinted := std.duplicate() as StandardMaterial3D
				var albedo := tinted.albedo_color
				if albedo.is_equal_approx(Color.WHITE):
					# White base reads as the role color while the texture
					# detail on top still shows through.
					tinted.albedo_color = target
				else:
					# Gentle tint: keeps original color character, shifts
					# toward the warm pastel palette. The albedo_texture
					# is preserved untouched.
					tinted.albedo_color = albedo.lerp(target, 0.3)
				array_mesh.surface_set_material(i, tinted)
				applied_any = true
		if applied_any:
			return

	# Non-ArrayMesh (PrimitiveMesh such as PlaneMesh) or a mesh with no
	# StandardMaterial3D surfaces: apply a single flat role material. This
	# only triggers when nothing textured was found, so textured meshes are
	# never collapsed to one flat color.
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
