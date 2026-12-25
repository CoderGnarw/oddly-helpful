# Roadmap

Oddly Helpful grows one playable milestone at a time. Nothing below ships
until the handling underneath it feels good. Dates are deliberately absent:
feel takes the time it takes.

## v0.1.0 (in progress)

One street, one workshop, one eccentric collector, three jobs in any order.

- Workshop with job board corkboard, notebook, mail-order catalog.
- First-person movement: walk, sprint, crouch, step-over, modest hop.
- Hybrid carry: snap hold with soft wobble, backpack grid, two-hand carry,
  drag for the very heavy, gentle toss, ghost placement with rotation.
- Repair (hold-to-use plus one multi-step showcase), spray-then-wipe
  cleaning, snap-kit assembly, fuzzy 0 to 3 star scoring.
- Wrong-tool outcomes, all five: crooked, temporary, funny, new problem,
  secret solution. One hidden clever solution per job.
- Herbert the collector, two wandering neighbours, dialogue with portrait,
  per-resident memory, visible referrals foreshadowed.
- Buttons currency, tips and discovery bonuses, next-morning parcels,
  workshop cosmetics, named reputation levels.
- Autosave plus 3 manual slots plus 2 rotating backups in AppData.
- Inno Setup installer on GitHub Releases, built automatically on tags.
- Options: volumes, fullscreen, quality presets, text size, subtitles,
  camera comfort (head bob, FOV, smoothing), rebindable keys.
- Soft ending: a thank-you scene and a "More odd jobs soon" card, then the
  street stays playable.

## After v0.1.0

- **Linux build.** One more export preset and a CI job. Stretch goal only
  after v0.1.0 (P1).
- **Gamepad support.** Stretch goal. The input actions are already named
  concepts (interact, toss, rotate), so pads can attach without rewiring
  gameplay (C2).
- **Temporary fixes decay.** Crooked and taped fixes could sag after a few
  in-game days and the client calls you back. Needs the abstract-day clock
  to be a swappable service first (I3, T10).
- **Photo mode.** Not in v1 (C7). A calm camera that pauses the world.
- **More residents and jobs.** Referrals Herbert mentions today become
  tomorrow's clients. Same street, deeper memory.
- **Workshop customization.** Cosmetics you can place yourself, beyond the
  pre-dressed items in the catalog.
- **String files for new languages.** German is the first planned
  translation. All player text already lives in `game/strings/` with keys
  (D5), so this is translation work, not code surgery.

## Co-op groundwork (architecture only, no networking yet)

Multiplayer is not built in v1. The code is prepared for it (P8):

- Game state lives in one serializable structure (`GameState`), separate
  from presentation (meshes, particles, HUD). See ARCHITECTURE.md.
- `user://` saves are plain JSON, so a future host could stream the same
  structure to guests.
- The abstract day counter is designed as a service boundary: a future
  co-op mode may use a different clock so players can work different jobs
  at different times (T10).
- Player hands and body are a swappable layer (D2), ready for customizable
  appearances later.
