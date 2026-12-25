class_name Restyle
extends RefCounted
## The restyle pass (Art Directive, Task 2): tint imported mesh trees toward
## the warm pastel palette so stock asset colors stop fighting the look.
##
## PRINCIPLE: textures survive, colors shift. The restyle NEVER replaces a
## textured material with a flat color. For each MeshInstance3D:
##   - If the mesh carries a textured material (Kenney GLB, KayKit GLB),
##     clone the existing StandardMaterial3D, gently tint its albedo toward
##     the palette role, and apply it BOTH as the mesh surface material
##     (surface_set_material) and as the instance material_override. The
##     albedo_texture is preserved untouched, so faces, hair, clothing
##     detail, and surface detail all survive.
##   - If the mesh is flat/untextured (Quaternius OBJ with plain-color MTL),
##     apply a full role material from the MaterialLibrary at both levels.
##
## Setting the material at both mesh-surface level and instance-override
## level maximizes the chance the renderer applies it: different renderers
## (Compatibility, Forward+, Mobile) honor different paths, and the
## windowed screenshot capture has proven unreliable across all of them.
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
## Inspect each surface for a StandardMaterial3D. If found, clone it, tint
## its albedo toward the palette role (keeping any albedo_texture), and apply
## the tinted clone at both the mesh-surface level (surface_set_material) and
## the instance level (material_override). If no StandardMaterial3D surface
## exists, apply the flat role material at both levels.
static func restyle_mesh(mesh: MeshInstance3D, palette: Palette, role_name: String) -> void:
	if mesh.mesh == null:
		return
	var target: Color = palette.role(role_name)

	# Build the tinted material: prefer a textured StandardMaterial3D surface,
	# fall back to the first StandardMaterial3D surface, fall back to flat.
	var tinted: StandardMaterial3D = null
	if mesh.mesh is ArrayMesh:
		var array_mesh: ArrayMesh = mesh.mesh as ArrayMesh
		var surface_count := array_mesh.get_surface_count()
		var first_std: StandardMaterial3D = null
		for i in surface_count:
			var existing: Material = array_mesh.surface_get_material(i)
			if existing is StandardMaterial3D:
				var std := existing as StandardMaterial3D
				if std.albedo_texture != null:
					tinted = std.duplicate() as StandardMaterial3D
					_apply_tint(tinted, target)
					break
				if first_std == null:
					first_std = std
			if tinted == null and first_std != null:
				tinted = first_std.duplicate() as StandardMaterial3D
				_apply_tint(tinted, target)

	if tinted == null:
		# No StandardMaterial3D surface: flat role material.
		tinted = MaterialLibrary.by_role(palette, role_name)

	# Apply at mesh-surface level (each surface gets the tinted material).
	if mesh.mesh is ArrayMesh:
		var am: ArrayMesh = mesh.mesh as ArrayMesh
		for i in am.get_surface_count():
			am.surface_set_material(i, tinted)

	# Also apply at instance level as a fallback for renderers that only
	# honor material_override.
	mesh.material_override = tinted


## Tint a StandardMaterial3D's albedo toward the target color, preserving
## any albedo_texture. White albedo becomes the full target; non-white
## albedo is gently lerped (0.3) toward the target so original character
## survives while still reading toward the palette.
##
## vertex_color_use is disabled because Kenney/KayKit GLBs bake bright
## primary vertex colors into the geometry. Those vertex colors override
## the material albedo during rendering, which is why proof screenshots show
## pure green/blue/magenta instead of the palette tint. Disabling
## vertex_color_use lets the tinted albedo (and texture) render instead.
## Textures stored in albedo_texture are unaffected by this setting.
static func _apply_tint(mat: StandardMaterial3D, target: Color) -> void:
	var albedo := mat.albedo_color
	if albedo.is_equal_approx(Color.WHITE):
		mat.albedo_color = target
	else:
		mat.albedo_color = albedo.lerp(target, 0.3)
	mat.vertex_color_use = false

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
