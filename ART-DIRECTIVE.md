# Art Directive

Standing rules for how *Oddly Helpful* looks and feels. These apply to every
future PR and override earlier "graybox is fine for now" assumptions. They
were issued as a hard shift: the game stops shipping visible placeholder
geometry and starts shipping dressed, restyled, cozy scenes.

## The rules

### No graybox merges

Any scene a player can walk into must use real, restyled assets. Graybox
geometry is only allowed for engine test rooms that players never see. If
a PR would merge a player-visible scene as cubes and capsules, it does not
merge.

### Every feature lands dressed

A new location, object or character arrives with its final-pass (or
close-to-final) assets, materials in the pastel palette, and its layered
sounds. Not with cubes.

### The palette is law

Every imported asset gets restyled toward the warm pastel script (cream,
terracotta, sage green, honey light) via material overrides, recoloring or
texture tinting. Stock asset colors are a starting point, not the result.
The concrete hex swatches and material-role tints live in `ART_GUIDE.md`.

### License ledger stays strict

Every newly added asset gets its row in `ASSETS.md` (source, author,
license, where used). CC0 only for models and textures. Music and SFX: CC0
or equivalent-attribution-free, otherwise ask at a gate.

### Size budget holds

Installed game stays under 500 MB. Commit only files actually used into the
repo (do not commit whole downloaded packs), keep the repo under roughly
300 MB, and use compressed import settings (VRAM-compressed textures, OGG
music, WAV foley).

## What stays unchanged

All non-visual decisions stand: handling feel, jobs, economy, the memory
system, installer pipeline, gates. Feel comes first for gameplay. If a
choice between "feels better" and "looks better" ever blocks a PR, feel
wins, but never ship the visual placeholder version of a player-visible
scene.

## Look review gate (Task 7)

Every PR and every milestone checklist now carries a standing acceptance
criterion:

- Post 2 to 4 in-game screenshots (or a short GIF) in the PR showing the
  dressed scene.
- A first-time viewer would say "that looks like a cozy indie game" without
  being told.
- No prop uses a stock color that fights the palette.
- Frame rate still meets the performance target in the dressed scene.

## Milestone M8 redefinition

Milestone M8 (the old "art pass") is now only: performance profiling, final
lighting polish, options menu and accessibility. Its art work has moved
forward into every milestone.

## Task 1 amendment: asset sourcing table

Assets are sourced from CC0 mirrors on GitHub (the sandbox reaches
`github.com` but not the original asset hosts). Each pack was verified
CC0 before any file was used. The full pack stays in the gitignored
`game/assets/_raw/` staging area; only curated, scene-used files are
committed. The per-asset rows with mirror URL and commit hash live in
`ASSETS.md`.

| Source | Mirror URL | Commit | License | Use |
|---|---|---|---|---|
| Kenney 3D (GLB) | https://github.com/Hidencod/tge-assets | `910146f` | CC0 | Houses, roads, furniture, nature, characters, buildings |
| Kenney audio | https://github.com/ETdoFresh/kenney.nl | `45df48c` | CC0 | Foley, UI, music, RPG stingers |
| Quaternius | https://github.com/tilakpatell/tilakverse-assets | `8506439` | CC0 | Street, stylized nature, animation library |
| KayKit characters | https://github.com/KayKit-Game-Assets/KayKit-Character-Pack-Adventures-1.0 | `672074b` | CC0 | Animated collector and townsfolk |
| Kenney vehicles | https://github.com/adamlehmann/mmo-assets (release `kenney-2026-10`) | release | CC0 | Vehicles (not yet integrated) |

Texture sources (Poly Haven, ambientCG) are planned and need host access
before they can be downloaded; they will be added to this table on import.

## First concrete proof

The first proof of this directive: a before/after screenshot pair of the
street and the workshop posted on Issue #1, followed by the dressed scenes
in playable artifact builds the owner can run.
