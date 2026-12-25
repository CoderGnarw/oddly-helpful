class_name Palette
extends Resource
## The warm pastel palette, as a shareable Godot Resource (Art Directive,
## Task 2). This is the single source of truth for color: the swatches are
## locked in ART_GUIDE.md and every restyled asset reads from here instead of
## a per-asset hardcoded color. Load it once via `load("res://scripts/palette.tres")`
## or reference the autoload, and pass it to the restyle layer and material
## library so a scene can be re-tinted by swapping one resource.

## Primary swatches (locked in ART_GUIDE.md).
export var cream_paper: Color = Color(1.0, 0.953, 0.878, 1.0)
export var honey_light: Color = Color(1.0, 0.851, 0.627, 1.0)
export var terracotta: Color = Color(0.878, 0.471, 0.337, 1.0)
export var sage_green: Color = Color(0.616, 0.745, 0.612, 1.0)
export var soft_sky: Color = Color(0.659, 0.847, 0.918, 1.0)
export var butter_yellow: Color = Color(0.969, 0.863, 0.435, 1.0)
export var warm_wood: Color = Color(0.784, 0.608, 0.427, 1.0)
export var dusty_rose: Color = Color(0.910, 0.706, 0.722, 1.0)
export var ink_brown: Color = Color(0.365, 0.251, 0.216, 1.0)

## Material-role tints (ART_GUIDE.md). A prop's role is decided by what it
## *is*, not by its stock color; the restyle layer maps each imported prop to
## one of these so the whole scene tints consistently toward the palette.
export var role_wood: Color = warm_wood
export var role_painted_wood: Color = cream_paper
export var role_metal: Color = ink_brown
export var role_fabric: Color = dusty_rose
export var role_plaster: Color = cream_paper
export var role_paper: Color = cream_paper
export var role_foliage: Color = sage_green
export var role_earth: Color = warm_wood
export var role_asphalt: Color = Color(0.52, 0.50, 0.48, 1.0)

## Resolve a named swatch to its Color. Returns Color.MAGENTA if the name
## is unknown, so a typo fails loudly instead of silently dropping a tint.
func swatch(name: String) -> Color:
	match name:
		"cream_paper": return cream_paper
		"honey_light": return honey_light
		"terracotta": return terracotta
		"sage_green": return sage_green
		"soft_sky": return soft_sky
		"butter_yellow": return butter_yellow
		"warm_wood": return warm_wood
		"dusty_rose": return dusty_rose
		"ink_brown": return ink_brown
	return Color.MAGENTA

## Resolve a material-role name to its tint Color.
func role(name: String) -> Color:
	match name:
		"wood": return role_wood
		"painted_wood": return role_painted_wood
		"metal": return role_metal
		"fabric": return role_fabric
		"plaster": return role_plaster
		"paper": return role_paper
		"foliage": return role_foliage
		"earth": return role_earth
		"asphalt": return role_asphalt
	return swatch(name)
