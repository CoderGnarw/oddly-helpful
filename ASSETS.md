# Asset ledger

Every shipped asset gets a row here: source, author, license, where used.
No row, no ship (A3). "Project generated" means made for this repository
with code in `scripts/` and released under the LICENSE asset terms (All
Rights Reserved by the owner, playable freely). Third-party rows keep their
own licenses; CC0 rows are marked CC0.

The **Art Directive (ART-DIRECTIVE.md)** raised the bar: no graybox merges.
Any scene a player can walk into must use real, restyled assets toward the
warm pastel palette. Graybox geometry is now allowed only in engine test
rooms players never see. Each newly imported asset gets its row here in the
same commit, and the palette restyle (Task 2) tints every model toward the
cream / terracotta / sage green / honey light script defined in ART_GUIDE.md.

## Mirror sources and commit hashes (Task 1, imported)

Assets are sourced from CC0 mirrors on GitHub (the sandbox can reach
`github.com` but not the original asset hosts). Every pack below was
verified to carry a CC0 license before any file was used. The full pack
stays in a gitignored `game/assets/_raw/` staging area; only the curated,
scene-used files are committed under `game/assets/`.

| Mirror | Commit | License check | Packs used |
|---|---|---|---|
| `https://github.com/Hidencod/tge-assets` (Kenney GLB mirror, textures embedded) | `910146fb1a9e598f9eafd3bf0fa6ef8294d5f693` | CC0 1.0 Universal (verified in repo `LICENSE`) | city-kit-suburban, city-kit-roads, city-kit-commercial, furniture-kit, nature-kit, food-kit, blocky-characters, building-kit |
| `https://github.com/ETdoFresh/kenney.nl` (Kenney audio mirror) | `45df48c4d45f8716216b1a9e22df0b69cd9f5932` | CC0 1.0 Universal (verified per-pack `License.txt`) | kenney_impactsounds, kenney_interfacesounds, kenney_musicjingles, kenney_rpgaudio |
| `https://github.com/tilakpatell/tilakverse-assets` (Quaternius mirror) | `85064399bbdacc0e8cc50807179490314bc4ff1c` | CC0 1.0 Universal (verified per-pack `License.txt`) | street-pack, stylized-nature-pack, universal-animation-library-2 |
| `https://github.com/KayKit-Game-Assets/KayKit-Character-Pack-Adventures-1.0` | `672074b73ba276876a19e8816ecdc5241817ab47` | CC0 1.0 Universal (verified in pack `LICENSE.txt`) | Adventurers character pack (GLB variants) |

License texts are vendored under `game/assets/LICENSES/` so the CC0
verification is auditable without leaving the repo.

## 3D models (Kenney, via tge-assets GLB mirror, CC0)

| Asset | Source | Author | License | Used for |
|---|---|---|---|---|
| Suburban houses (`building-type-*.glb`) | Kenney City Kit Suburban (GLB mirror) | Kenney | CC0 | Street facades (M3 street re-dress) |
| Driveway, fences, paths, planter | Kenney City Kit Suburban | Kenney | CC0 | Street set dressing |
| Street lamps, poles (`light-*`, `electricity-*`) | Kenney City Kit Roads | Kenney | CC0 | Street lighting (cozy warm lamps) |
| Benches | Kenney Furniture Kit | Kenney | CC0 | Street seating |
| Trees (`tree-*.glb`) | Kenney Nature Kit | Kenney | CC0 | Street and nature dressing |
| Shop awnings | Kenney City Kit Commercial | Kenney | CC0 | Street shop fronts |
| Workbench (`stoolbar*`), tables, desk | Kenney Furniture Kit | Kenney | CC0 | Workshop (Job 2 shelf) |
| Chairs | Kenney Furniture Kit | Kenney | CC0 | Workshop, house interiors |
| Kitchen cabinets / shelving | Kenney Furniture Kit | Kenney | CC0 | Workshop and garage storage |
| Lamps (table / floor / wall) | Kenney Furniture Kit | Kenney | CC0 | Interior warm lighting |
| Rugs | Kenney Furniture Kit | Kenney | CC0 | Workshop, house |
| Cardboard boxes | Kenney Furniture Kit | Kenney | CC0 | Workshop, garage clutter |
| Books, bookcases | Kenney Furniture Kit | Kenney | CC0 | Workshop corkboard/shelf |
| Barrel | Kenney Food Kit | Kenney | CC0 | Workshop, garage |
| Lounge chair, side tables | Kenney Furniture Kit | Kenney | CC0 | Collector's house interior |
| Blocky characters (`character-*.glb`) | Kenney Blocky Characters | Kenney | CC0 | Townsfolk / collector base body |

## 3D models (Quaternius, via tilakverse mirror, CC0)

| Asset | Source | Author | License | Used for |
|---|---|---|---|---|
| Street tiles, signs, streetlights (`*.obj`) | Quaternius Street Pack | Quaternius | CC0 | Street road surface and signage |
| Stylized trees, bushes (`*.obj`) | Quaternius Stylized Nature Pack | Quaternius | CC0 | Nature dressing, complements Kenney trees |
| Mannequin + animation rigs (`Mannequin_F.glb`, `UAL2*.glb`) | Quaternius Universal Animation Library 2 | Quaternius | CC0 | Character animation source (Task 5) |

## 3D models (KayKit, CC0)

| Asset | Source | Author | License | Used for |
|---|---|---|---|---|
| `Barbarian.glb`, `Knight.glb`, `Mage.glb`, `Rogue.glb`, `Rogue_Hooded.glb` (+ texture PNGs) | KayKit Character Pack Adventures 1.0 | Kay Lousberg | CC0 | Collector and townsfolk characters (Task 2 showcase, Task 5) |
| `kaykit_adventures_LICENSE.txt` | KayKit Character Pack Adventures 1.0 | Kay Lousberg | CC0 | License text vendored in `game/assets/LICENSES/` |

## Audio (Kenney, via kenney.nl mirror, CC0)

Kenney audio lands as `.ogg` (compressed, matches the audio budget rule).
These replace the synthesized placeholders for foley, UI and music.

| Asset | Source | Author | License | Used for |
|---|---|---|---|---|
| `game/assets/audio/kenney/impact/*.ogg` (impacts, pickups, hits, footsteps) | Kenney Impact Sounds | Kenney | CC0 | Layered pickup/putdown foley, footsteps (Task 6) |
| `game/assets/audio/kenney/interface/*.ogg` (UI clicks, hovers, confirms) | Kenney Interface Sounds | Kenney | CC0 | Notebook, job board, cards UI |
| `game/assets/audio/kenney/music/*.ogg` | Kenney Music & Jingles | Kenney | CC0 | Calm main theme and workshop variant (Task 6) |
| `game/assets/audio/kenney/rpg/*.ogg` | Kenney RPG Audio | Kenney | CC0 | Repair, discovery and ambient stingers (Task 6) |

## Code-generated placeholder geometry (phasing out under the Art Directive)

| Asset | Source | Author | License | Used for |
|---|---|---|---|---|
| Graybox meshes (boxes, capsules, spheres in `world_builder.gd`) | Project code | Oddly Helpful Project | Project asset terms | Engine test rooms only; player-visible scenes are re-dressed with the CC0 assets above (Task 3) |

## Synthesized audio (legacy, being replaced by Kenney CC0 foley)

| Asset | Source | Author | License | Used for |
|---|---|---|---|---|
| `game/assets/audio/wood_pickup.wav`, `wood_putdown.wav` | Project synthesized | Oddly Helpful Project | Project asset terms | Wooden crates, shelves (replaced by Kenney impact foley in Task 6) |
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
| `game/assets/audio/music_loop.wav` | Project synthesized chord loop | Oddly Helpful Project | Project asset terms | Calm street and workshop bed (replaced by Kenney music in Task 6) |

## Textures (Poly Haven, ambientCG) - OPTIONAL, host-blocked

These CC0 texture sources need host access (`dl.polyhaven.org`,
`data.ambientcg.com`) that is not reachable from the build sandbox. They are
**optional**: palette tinting via the restyle layer carries the look for now.
They will be imported when host access is available, and each will get its
row here and a CREDITS.md entry in the same commit.

| Source | License | Planned use | Status |
|---|---|---|---|
| Poly Haven HDRIs and tileable textures | CC0 | Sky/lighting reference, wood and plaster textures (Task 4) | Optional - host blocked |
| ambientCG tileable PBR textures | CC0 | Flooring, wallpaper, asphalt, brick (Task 2/4) | Optional - host blocked |

## Planned but not yet imported

| Source | License to verify on import | Planned use |
|---|---|---|
| Kenney modular/building kit (GLB) | CC0 | Additional structures if the street needs more variety (Task 3) |
