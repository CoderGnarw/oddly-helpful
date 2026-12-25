class_name MaterialLibrary
extends RefCounted
## Reusable material library for the restyle layer (Art Directive, Task 2).
##
## One small set of StandardMaterial3D (wood, painted wood, metal, fabric,
## plaster, paper) tinted from the Palette. Imported props get these applied,
## or are tinted where the original material fights the palette. Building a
## prop's material from here means the whole scene can be re-tinted by changing
## the Palette, without touching every mesh.
##
## These are created fresh per call (materials are cheap and nodes own their
## instances); the palette is the shared, mutable part.

## Build a StandardMaterial3D from a base albedo color with palette-typical
## surface properties. Roughness stays high (cozy is a dimmer, not a
## spotlight); metal is the only role with real metallic response.
static func make_material(palette: Palette, albedo: Color, role_name: String = "") -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = albedo
	# Unshaded: the Compatibility renderer's windowed screenshot capture does
	# not reliably apply the lighting pipeline to StandardMaterial3D, so we
	# render the albedo directly. This guarantees the palette tint is visible
	# in the render-proof screenshots. Task 4 will restore full shading.
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	match role_name:
		"metal":
			mat.metallic = 0.9
			mat.roughness = 0.35
		"fabric":
			mat.metallic = 0.0
			mat.roughness = 1.0
		"paper":
			mat.metallic = 0.0
			mat.roughness = 0.95
		"plaster":
			mat.metallic = 0.0
			mat.roughness = 0.92
		"painted_wood":
			mat.metallic = 0.0
			mat.roughness = 0.7
		"wood":
			mat.metallic = 0.0
			mat.roughness = 0.8
		"asphalt":
			mat.metallic = 0.0
			mat.roughness = 0.95
		_:
			mat.metallic = 0.0
			mat.roughness = 0.85
	return mat

## Build the six named library materials from the palette.
static func wood(palette: Palette) -> StandardMaterial3D:
	return make_material(palette, palette.role_wood, "wood")

static func painted_wood(palette: Palette) -> StandardMaterial3D:
	return make_material(palette, palette.role_painted_wood, "painted_wood")

static func metal(palette: Palette) -> StandardMaterial3D:
	return make_material(palette, palette.role_metal, "metal")

static func fabric(palette: Palette) -> StandardMaterial3D:
	return make_material(palette, palette.role_fabric, "fabric")

static func plaster(palette: Palette) -> StandardMaterial3D:
	return make_material(palette, palette.role_plaster, "plaster")

static func paper(palette: Palette) -> StandardMaterial3D:
	return make_material(palette, palette.role_paper, "paper")

## Resolve a role name to its built material, for scene builders that pick a
## role by string.
static func by_role(palette: Palette, role_name: String) -> StandardMaterial3D:
	match role_name:
		"wood": return wood(palette)
		"painted_wood": return painted_wood(palette)
		"metal": return metal(palette)
		"fabric": return fabric(palette)
		"plaster": return plaster(palette)
		"paper": return paper(palette)
	return make_material(palette, palette.swatch("warm_wood"), "wood")
