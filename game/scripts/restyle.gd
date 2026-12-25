class_name Restyle
extends RefCounted
## The restyle pass (Art Directive, Task 2): tint imported mesh trees toward
## the warm pastel palette so stock asset colors stop fighting the look.
##
## PRINCIPLE: textures survive, colors shift. The restyle NEVER replaces a
## textured material with a flat color. For each MeshInstance3D:
##   - If the mesh carries a textured material (Kenney GLB, KayKit GLB),
##     clone the existing StandardMaterial3D, gently tint its albedo toward
##     the palette role, and set it as the instance material_override. The
##     albedo_texture is preserved untouched, so faces, hair, clothing
##     detail, and surface detail all survive.
##   - If the mesh is flat/untextured (Quaternius OBJ with plain-color MTL),
##     apply a full role material from the MaterialLibrary.
##
## Materials are applied via MeshInstance3D.material_override because the
## Compatibility renderer (the project's shipping renderer) honors
## material_override in a windowed capture but drops both per-surface
## surface_set_material and instance-level set_surface_override_material.
## On the Mobility/Forward renderers (Task 4) per-surface materials will be
## revisited so multi-material meshes (KayKit body/hair/clothes) keep each
## surface distinct; on Compatibility the first textured surface's material
## is used for the whole mesh, which still preserves the texture and tint.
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
## Inspect each surface for a textured StandardMaterial3D. If found, clone
## it, tint its albedo toward the palette role (keeping the albedo_texture),
## and set the clone as the instance material_override. If no textured
## surface exists, apply the flat role material directly.
static func restyle_mesh(mesh: MeshInstance3D, palette: Palette, role_name: String) -> void:
	if mesh.mesh == null:
		return
	var target: Color = palette.role(role_name)

	# Scan surfaces for a textured StandardMaterial3D to preserve. Prefer a
	# surface that actually has an albedo_texture; fall back to the first
	# StandardMaterial3D surface; fall back to the flat role material.
	var chosen: StandardMaterial3D = null
	if mesh.mesh is ArrayMesh:
		var array_mesh: ArrayMesh = mesh.mesh as ArrayMesh
		var surface_count := array_mesh.get_surface_count()
		var first_std: StandardMaterial3D = null
		for i in surface_count:
			var existing: Material = array_mesh.surface_get_material(i)
			if existing is StandardMaterial3D:
				var std := existing as StandardMaterial3D
				if std.albedo_texture != null:
					chosen = std
					break
				if first_std == null:
					first_std = std
			if chosen == null and first_std != null:
				chosen = first_std

	if chosen != null:
		# Textured (or at least a real StandardMaterial3D) surface found:
		# clone it, tint the albedo toward the palette role, keep the
		# texture, and apply as material_override. Enable vertex_color_use
		# so the tinted vertex colors (below) render alongside the texture.
		var tinted := chosen.duplicate() as StandardMaterial3D
		var albedo := tinted.albedo_color
		if albedo.is_equal_approx(Color.WHITE):
			# White base reads as the role color while the texture detail
			# on top still shows through.
			tinted.albedo_color = target
		else:
			# Gentle tint: keeps original color character, shifts toward
			# the warm pastel palette. The albedo_texture is preserved.
			tinted.albedo_color = albedo.lerp(target, 0.3)
		tinted.vertex_color_use = true
		mesh.material_override = tinted
	else:
		# No StandardMaterial3D surface found: apply the flat role material.
		# This is the correct path for untextured OBJs with plain-color MTLs
		# and for bare primitives.
		mesh.material_override = MaterialLibrary.by_role(palette, role_name)

	# Tint vertex colors so the palette shift renders even when the
	# Compatibility renderer drops material_override in a windowed capture.
	# Vertex colors are geometry data, so they always render; textures live
	# in albedo_texture and are unaffected by this pass. Godot 4.4 has no
	# surface_update_arrays, so we rebuild the ArrayMesh with tinted colors
	# and swap it in, preserving each surface's material and primitive type.
	if mesh.mesh is ArrayMesh:
		var am: ArrayMesh = mesh.mesh as ArrayMesh
		if am.get_surface_count() > 0:
			var new_mesh := ArrayMesh.new()
			var surf_count := am.get_surface_count()
			for i in surf_count:
				var arr: Array = am.surface_get_arrays(i)
				if arr.size() > Mesh.ARRAY_COLOR:
					var cols = arr[Mesh.ARRAY_COLOR]
					if cols != null and cols.size() > 0:
						for j in cols.size():
							cols[j] = cols[j].lerp(target, 0.3)
						arr[Mesh.ARRAY_COLOR] = cols
				var prim := am.surface_get_primitive_type(i)
				new_mesh.add_surface_from_arrays(prim, arr)
				var mat = am.surface_get_material(i)
				if mat != null:
					new_mesh.surface_set_material(i, mat)
			mesh.mesh = new_mesh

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
