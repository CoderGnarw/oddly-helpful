class_name Restyle
extends RefCounted
## The restyle pass (Art Directive, Task 2): tint imported mesh trees toward
## the warm pastel palette so stock asset colors stop fighting the look.
##
## PRINCIPLE: textures survive, colors shift. The restyle NEVER replaces a
## textured material with a flat color.
##
## ROLE CLASSIFICATION (see ART_GUIDE.md "Restyle system"):
##   PAINTABLE surfaces (plaster, painted_wood, paper, asphalt) are tinted
##   toward the palette role: white albedo becomes the full role color,
##   non-white albedo is gently lerped (0.3) toward the role. A green roof
##   lerped toward cream reads as muted sage, not mint.
##   NATURAL surfaces (wood, foliage, fabric, metal, earth) are preserved
##   completely: the source albedo_color and albedo_texture are kept
##   untouched (no lerp). Leaves read green, wood reads wood, skin and hair
##   keep their character.
##
## For each MeshInstance3D surface:
##   - Clone the surface's OWN StandardMaterial3D (preserving albedo_texture).
##   - Apply the tint according to the surface's role classification.
##   - Set the clone back on that surface (surface_set_material) and as the
##     instance material_override (for renderers that only honor overrides).
##   - If no StandardMaterial3D surface exists, apply the flat role material.
##
## vertex_color_use is disabled on all materials because Kenney/KayKit GLBs
## bake bright primary vertex colors into geometry that would otherwise
## override the material albedo during rendering.
##
## The tint is intentionally gentle (0.3) for paintable surfaces so a textured
## asset keeps its character while still reading toward the warm pastel
## palette. Natural surfaces are never tinted - their source color variation
## is the point.

## Walk a node tree and restyle every MeshInstance3D it contains. Returns the
## number of meshes tinted, so a caller can assert the pass actually did work
## (a silently-empty restyle is a bug worth surfacing in smoke output).
static func restyle_tree(root: Node, palette: Palette, default_role: String = "wood") -> int:
	var count := 0
	for mesh_node in _meshes_under(root):
		restyle_mesh(mesh_node, palette, default_role)
		count += 1
	return count

## Classify a role name as paintable or natural.
##
## Paintable surfaces (walls, roofs, trim, painted accents, roads) are
## recolored toward the palette. Natural surfaces (wood, foliage, fabric,
## metal, earth) are preserved completely - their source texture and color
## variation are the point and must not be bleached.
##
## This table is the single source of truth for the classification; document
## it in ART_GUIDE.md and update both together.
static func is_paintable(role_name: String) -> bool:
	match role_name:
		"plaster", "painted_wood", "paper", "asphalt":
			return true
	return false

## Restyle a single MeshInstance3D.
##
## For each surface of the mesh: clone that surface's own StandardMaterial3D
## (preserving albedo_texture), apply the tint according to the role
## classification (paintable = lerp toward palette, natural = preserve), set
## it back on the surface via surface_set_material, and also set it as the
## instance material_override. If no StandardMaterial3D surfaces exist, apply
## the flat role material.
static func restyle_mesh(mesh: MeshInstance3D, palette: Palette, role_name: String) -> void:
	if mesh.mesh == null:
		return
	var target: Color = palette.role(role_name)
	var paintable: bool = is_paintable(role_name)

	if mesh.mesh is ArrayMesh:
		var am: ArrayMesh = mesh.mesh as ArrayMesh
		var surface_count := am.get_surface_count()
		var found_std := false
		for i in surface_count:
			var existing: Material = am.surface_get_material(i)
			if existing is StandardMaterial3D:
				found_std = true
				var std := existing as StandardMaterial3D
				var tinted := std.duplicate() as StandardMaterial3D
				_apply_tint(tinted, target, paintable)
				am.surface_set_material(i, tinted)

		# Also set material_override to the last tinted surface's material
		# as a fallback for renderers that only honor instance overrides.
		if found_std:
			var last_mat: Material = am.surface_get_material(surface_count - 1)
			if last_mat is StandardMaterial3D:
				mesh.material_override = last_mat
			return

	# No StandardMaterial3D surfaces (bare primitive, untextured OBJ): apply
	# the flat role material. Paintable surfaces get the palette color;
	# natural surfaces get a material matching their source character.
	mesh.material_override = MaterialLibrary.by_role(palette, role_name)


## Apply the tint to a cloned StandardMaterial3D according to the role
## classification.
##
## For paintable surfaces: white albedo becomes the full role color (the
## texture on top shows the detail); non-white albedo is gently lerped (0.3)
## toward the role so the original character survives while reading toward
## the palette.
##
## For natural surfaces: the albedo is left completely untouched. The source
## color variation (wood grain, leaf green, fabric hue) is preserved as-is.
## vertex_color_use is disabled on all materials so baked GLB vertex colors
## do not override the albedo/texture during rendering.
static func _apply_tint(mat: StandardMaterial3D, target: Color, paintable: bool) -> void:
	mat.vertex_color_use = false
	if not paintable:
		# Natural surface: preserve source albedo and texture completely.
		# No lerp - leaves read green, wood reads wood, skin reads skin.
		return
	var albedo := mat.albedo_color
	if albedo.is_equal_approx(Color.WHITE):
		mat.albedo_color = target
	else:
		mat.albedo_color = albedo.lerp(target, 0.3)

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
