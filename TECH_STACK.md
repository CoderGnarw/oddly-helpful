# Tech stack decision (Gate G1)

## Decision

Oddly Helpful is built with **Godot 4.4-stable** using **GDScript**, the
Compatibility renderer, and exported for **Windows 10/11 64-bit**.
The installer is built with **Inno Setup 6** in GitHub Actions on a
`windows-latest` runner. The Godot version is pinned in the workflows so a
release built next year uses the same engine as today.

Status: this is the recommendation from the briefing's expected default.
Because this first build was prepared in a fully autonomous run, it is
flagged here and in DECISIONS.md for owner override at Gate G1. Nothing in
the game content depends on it beyond the export step, so swapping engines
later would only touch the project and pipeline files.

## Why Godot 4.4 + GDScript fits this game

- **Tiny downloads.** A Godot Compatibility export plus a small game is tens
  of megabytes, far under the 500 MB budget (P3). There is no runtime to
  install next to the game.
- **Free forever.** Godot is MIT licensed. No per-seat fees, no runtime fees,
  no launcher account. The owner never owes money for players to play.
- **Stylized 3D is its home turf.** Warm baked-looking light, soft pastel
  materials, simple shapes and readable silhouettes are exactly what the
  Compatibility renderer does well, and it runs comfortably on a mid-range
  PC from about five years ago (P4).
- **Physics is good enough for cozy handling.** RigidBody3D, character
  bodies with floor snapping and step handling cover grab, carry wobble,
  toss, drag and settle without extra middleware (H1 to H11).
- **Beginner readable code.** GDScript reads like friendly Python. Tunables
  live in JSON files under `game/data/` with comments in MODDING.md, so the
  owner can change feel, prices and job rules without touching code.
- **One-command CI export.** Godot exports headlessly from a Windows runner:
  `Godot --headless --export-release "Windows Desktop" ...`. That is the
  whole game build step in release.yml, then Inno Setup wraps it.
- **Saves land in the right place for free.** Godot's `user://` path maps to
  the Windows user data folder (AppData), never next to the exe (P5).
- **Future proofing.** A Linux export is a preset away after v0.1.0, and the
  state/presentation split in ARCHITECTURE.md keeps a later co-op mode
  possible without networking in v1 (P8).

## Honest trade-offs

- GDScript is slower than C# at extreme scale. This game has one street and
  a handful of residents, so scale is not the risk. Feel is.
- Godot's 3D job is good, not magical. The look comes from palette, light
  and shape discipline (ART_GUIDE.md), not from expensive shaders.
- The installer is unsigned in v1. Windows SmartScreen will say "unknown
  publisher". The install guide explains this honestly, and code signing is
  on ROADMAP.md.

## Alternatives considered and rejected

- **Unity:** capable, but licensing changes and account friction are a poor
  fit for a free cozy game with a beginner owner, and exports are heavier.
- **Unreal:** powerful, but oversized for simple shapes and a sub-500 MB
  installer, and harder for a beginner to read.
- **Hand-rolled web build:** smallest install, but first-person physics
  handling and a native installer feel would be fights the game does not
  need in v1.

## Pinned versions

| Tool | Version | Where pinned |
|---|---|---|
| Godot | 4.4-stable | `.github/workflows/build.yml`, `release.yml` |
| Renderer | GL Compatibility | `game/project.godot` |
| Inno Setup | 6.x (Chocolatey `innosetup`) | `release.yml` |
| Python (checks only) | 3.12 | workflows, `tests/` |

Bumping Godot is a deliberate milestone task: change the pin in both
workflows, re-import the project, run the smoke test and the manual
checklist in docs/testing-checklist.md, then tag.
