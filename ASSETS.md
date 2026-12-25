# Asset ledger

Every shipped asset gets a row here: source, author, license, where used.
No row, no ship (A3). "Project generated" means made for this repository
with code in `scripts/` and released under the LICENSE asset terms (All
Rights Reserved by the owner, playable freely). Third-party rows keep their
own licenses; CC0 rows are marked CC0.

## Code-generated placeholder geometry

| Asset | Source | Author | License | Used for |
|---|---|---|---|---|
| All graybox meshes (boxes, capsules, spheres built in `world_builder.gd`) | Project code | Oddly Helpful Project | Project asset terms | Street, workshop, garage, props in M1 to M3 prototype |

## Audio (synthesized in-repo, see scripts/make_placeholder_audio.py)

| Asset | Source | Author | License | Used for |
|---|---|---|---|---|
| `game/assets/audio/wood_pickup.wav`, `wood_putdown.wav` | Project synthesized | Oddly Helpful Project | Project asset terms | Wooden crates, shelves |
| `game/assets/audio/metal_pickup.wav`, `metal_putdown.wav` | Project synthesized | Oddly Helpful Project | Project asset terms | Toolbox, spoons, screws |
| `game/assets/audio/fabric_pickup.wav`, `fabric_putdown.wav` | Project synthesized | Oddly Helpful Project | Project asset terms | Cushion, glove, cloth |
| `game/assets/audio/plush_pickup.wav`, `plush_putdown.wav` | Project synthesized | Oddly Helpful Project | Project asset terms | Plush duck (squeak) |
| `game/assets/audio/tool_mallet.wav` | Project synthesized | Oddly Helpful Project | Project asset terms | Rubber mallet outcome gags |
| `game/assets/audio/tool_wrench.wav` | Project synthesized | Oddly Helpful Project | Project asset terms | Wrench ratchet ticks |
| `game/assets/audio/tool_tape.wav` | Project synthesized | Oddly Helpful Project | Project asset terms | Duct tape rip |
| `game/assets/audio/tool_spray.wav` | Project synthesized | Oddly Helpful Project | Project asset terms | Cleaning step one |
| `game/assets/audio/tool_wipe.wav` | Project synthesized | Oddly Helpful Project | Project asset terms | Cleaning step two |
| `game/assets/audio/repair_tick.wav`, `repair_done.wav`, `success_sting.wav` | Project synthesized | Oddly Helpful Project | Project asset terms | Repair progress and completion |
| `game/assets/audio/ui_click.wav`, `ui_open.wav` | Project synthesized | Oddly Helpful Project | Project asset terms | Notebook, job board, cards |
| `game/assets/audio/music_loop.wav` | Project synthesized chord loop | Oddly Helpful Project | Project asset terms | Calm street and workshop bed music |

These synthesized sounds are honest placeholders with the right layered
roles (attack transient plus body plus tail) at the right lengths. The M8
art and audio pass replaces them with recorded or CC0 library foley, each
replacement adding its own row here before it ships.

## Planned third-party sources (no files imported yet)

| Source | License to verify on import | Planned use |
|---|---|---|
| Kenney (kenney.nl) model and audio packs | CC0 | Dressed props, foley library |
| Quaternius ultimate props packs | CC0 | Furniture and street props |
| Poly Haven textures | CC0 | Wood and paper warmth in M8 |

Nothing from these sources is in the game yet, so there is nothing to
credit beyond the plan. When a pack is imported, its row is added here and
summarized in CREDITS.md in the same commit.
