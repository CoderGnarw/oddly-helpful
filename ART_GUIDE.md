# Art guide

North stars: **Untitled Goose Game** (simple shapes, readable silhouettes,
humor through movement) plus **A Short Hike** (painterly warmth, cozy light).
Stylized over realistic, always. If a shape cannot be read at a glance from
across the street, it is too complicated.

## Color palette (locked)

Warm pastels. Cream, terracotta, sage, honey light. These swatches are the
contract; new colors must argue their way in here first.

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

Rules:

- Saturation stays low. Cozy is a dimmer, not a spotlight.
- One warm light source sells every scene. Shadows are soft and short.
- UI paper is cream with ink-brown text. No dashboard blues, no glassmorphism.
- Color never carries gameplay alone (C5). Validity, sorting and repair
  states always pair color with an icon, label or shape.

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
