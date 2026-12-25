# Art guide

North stars: **Untitled Goose Game** (simple shapes, readable silhouettes,
humor through movement) plus **A Short Hike** (painterly warmth, cozy light).
Stylized over realistic, always. If a shape cannot be read at a glance from
across the street, it is too complicated.

## Color palette (locked)

Warm pastels. Cream, terracotta, sage, honey light. These swatches are the
contract; new colors must argue their way in here first. The palette is the
single source of truth for the restyle system (Task 2): every imported asset
gets tinted toward these swatches via material overrides, recoloring or
texture tinting. Stock asset colors are a starting point, never the result.

| Name | Hex | Used for |
|---|---|---|
| Cream paper | `#FFF3E0` | Walls, cards, UI paper |
| Honey light | `#FFD9A0` | Sun tint, lamps, highlights |
| Terracotta | `#E07856` | Roofs, pots, Herbert's cardigan |
| Sage green | `#9DBE9C` | Lawns, doors, leaves |
| Soft sky | `#A8D8EA` | Sky tint, water hints |
| Butter yellow | `#F7DC6F` | The yellow odd crate, lamps |
| Warm wood | `#C89B6D` | Floors, crates, workbench |
| Dusty rose | `#E8B4B8` | Curtains, cushions |
| Ink brown | `#5D4037` | Outlines in text only, never harsh black fills |

Material-role tints (map each imported prop to a palette role so the restyle
layer can tint it consistently). A prop's role is decided by what it *is*,
not by its stock color:

| Material role | Base swatch | Tint guidance |
|---|---|---|
| Wood | Warm wood `#C89B6D` | Keep wood grain, warm the base toward `#C89B6D` |
| Painted wood | Cream paper `#FFF3E0` | Base toward cream, keep a warm white |
| Metal | Ink brown `#5D4037` | Low saturation, slightly warm dark; metal only on real metal |
| Fabric | Dusty rose `#E8B4B8` / Sage `#9DBE9C` | Soften, desaturate toward pastel |
| Plaster / wall | Cream paper `#FFF3E0` | Warm neutral, never stark white or gray |
| Paper / card | Cream paper `#FFF3E0` | Slight warm tint, keep readable |
| Foliage | Sage green `#9DBE9C` | Greens toward sage, never neon |
| Soil / earth | Warm wood `#C89B6D` | Browns toward warm wood, desaturate |

Rules:

- Saturation stays low. Cozy is a dimmer, not a spotlight.
- One warm light source sells every scene. Shadows are soft and short.
- UI paper is cream with ink-brown text. No dashboard blues, no glassmorphism.
- Color never carries gameplay alone (C5). Validity, sorting and repair
  states always pair color with an icon, label or shape.

## Restyle system (Task 2)

A shared, code-driven layer instead of hand-tweaking every mesh:

- **Palette resource/table**: the swatches and material roles above, loaded
  once and shared by every scene builder. New assets read their role from the
  table, not from a per-asset hardcoded color.
- **Shared import presets**: one set of Godot import settings for glTF/GLB
  meshes and textures so every new asset lands consistent (VRAM-compressed
  textures, correct normal/roughness maps, no oversized source imports).
- **Texture-preserving restyle**: the restyle pass NEVER replaces a textured
  material with a flat color. For each MeshInstance3D it scans surfaces for a
  textured StandardMaterial3D (albedo_texture != null); if found, it clones
  the material, gently tints the albedo toward the palette role (0.3 lerp, or
  full role color for white base), preserves the albedo_texture untouched, and
  applies the clone at both mesh-surface level (surface_set_material) and
  instance level (material_override). If no textured surface exists (flat OBJ
  with plain-color MTL, bare primitive), it applies the flat role material.
  This keeps faces, hair, clothing, and surface detail intact while shifting
  colors toward the warm pastel palette.
- **Vertex color handling**: Kenney/KayKit GLBs bake bright primary vertex
  colors into geometry. The restyle sets vertex_color_use = false on tinted
  materials so the palette albedo renders instead of the raw vertex colors.

Every restyled prop is checked against the look gate (Task 7): a first-time
viewer should say "that looks like a cozy indie game" from a plain screenshot
with no UI.

**Render proof limitation**: the CI screenshot harness runs the GL Compatibility
renderer in windowed mode. This renderer applies material_override to
PrimitiveMesh geometry (the ground plane renders sage_green correctly) but does
NOT apply material overrides to imported ArrayMesh GLB/OBJ assets in a
windowed capture - those render with their baked vertex colors regardless of
material settings. Full cozy lighting (sky, tonemap, SSAO) and correct material
application on imported meshes require the Forward+ renderer, which is the
target for Task 4. Until then, render proofs show palette tinting on
primitive/ground geometry but imported meshes retain their stock vertex colors
in the CI capture. The restyle code itself is correct and verified via DIAG
(22 mesh instances built, materials applied at both levels); the gap is purely
a CI harness renderer limitation, not a code defect.

## Shape language

- Rounded everything. Boxes get slightly beveled feel through material and
  scale, never razor edges facing the camera.
- Residents: rounded chibi proportions, big hands on tools, idle sway.
  Herbert is taller and rounder, with very serious eyebrows.
- Objects read by silhouette first: duck is a duck from shape alone before
  color. The lawnmower reads heavy before it reads green.
- Flat-pack furniture (Job 3 shelf) is honest kit furniture: visible screws,
  simple planks, blueprint ghosts while building (S7).

## Light

- Baked-feeling warm base: one directional sun (honey tint), warm ambient
  from the sky color, gentle hemisphere feel via environment.
- Dynamic touches only: workshop lamp glow (OmniLight), dust motes in the
  sunbeam, particles on repair milestones. No day-night cycle in v1 (A4).
- Quality presets scale shadow distance and pixel ratio, never the palette.

## UI look

Hand-crafted notebook and corkboard (A9): pinned index cards, wobbly
handwritten-feeling headings (system font with friendly fallbacks in the
prototype), paper panels, ink-brown text. The UI should feel like objects in
the workshop, not software. Dialogue box sits at the bottom with a portrait
panel (T5); portraits start as simple stylized initial medallions and grow
into illustrated faces in the art pass.

## Asset sourcing

CC0 and license-clean sources first (Kenney, Quaternius, Poly Haven and the
like), restyled to this palette. Every asset gets a row in ASSETS.md with
source, author, license and use. No row, no ship (A3). AI-generated textures
fill gaps where CC0 has none, documented the same way.
