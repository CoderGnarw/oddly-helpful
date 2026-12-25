# Architecture

This document is for a curious beginner, not just a professional. If a term
is new, the short version is always given first.

## The one idea to remember

**Game state and game presentation are kept apart.**

- *State* is the truth about the game: money, day number, which jobs are
  done, where every object sits, what Herbert remembers about you. State is
  plain data (numbers, strings, lists) in one place: `GameState`
  (`game/scripts/game_state.gd`).
- *Presentation* is what the player sees and hears: meshes, particles,
  sounds, HUD labels. Presentation reads state and shows it. It never
  invents truth.

Why split them? Three reasons. Saves become easy (serialize the state,
done). Tests become easy (scoring math can run without a window). And a
future co-op mode needs exactly this split: a host can send state to guests
while each machine presents it locally (P8). No networking is built in v1;
the seam is the point.

## Where things live

| Folder | What is in it | Beginner note |
|---|---|---|
| `game/scripts/` | All GDScript logic, commented for reading | Start with `main.gd` |
| `game/data/` | Tunable numbers as JSON (feel, economy, jobs, tools) | Change numbers here, not in code |
| `game/strings/en.strings` | Every player-facing sentence, by key | No sentence lives in code (D5) |
| `game/assets/audio/` | Generated placeholder foley and music loops | Ledger in ASSETS.md |
| `game/main.tscn` | One root node; the world is built by `main.gd` helpers | Keeps the scene human-readable |

The prototype builds its graybox street in code (`world_builder.gd` box and
ramp helpers) instead of hand-placing hundreds of nodes in the editor. That
is deliberate for M1 to M3: the layout is readable top to bottom, and dressed
scenes can replace builders area by area later without touching systems.

## Autoloads (always-running singletons)

Registered in `game/project.godot`, in this order:

1. **Strings** (`strings.gd`): loads `en.strings` once. Code asks for text
   by key: `Strings.t("job1_title")`. Missing keys fall back to the key name
   so a typo shows up as visible text, not a crash.
2. **GameConfig** (`config_loader.gd`): loads every JSON file in
   `game/data/`, plus `version.txt`. Code reads tunables with safe defaults,
   so deleting a line degrades gracefully instead of exploding.
3. **GameState** (`game_state.gd`): the serializable truth plus save slots.
   `to_dict()` / `from_dict()` convert to and from plain dictionaries.

## Main systems

- **Player** (`player.gd`): first-person controller. Walk, sprint, crouch,
  automatic step-over (floor snap length), modest hop. Camera comfort lives
  here, driven by options: head bob toggle, FOV slider, smoothing toggle.
- **Carry** (in `player.gd` + `holdable.gd`): raycast grab picks a
  `Holdable` rigid body. While held, the body is frozen kinematically and
  eased toward a hold anchor in front of the camera with a spring, which
  gives the soft wobble (H1). Dropping unfreezes it with real physics.
  Heavy items set a two-hand flag: slower walk, no sprint. Very heavy items
  accept a drag where the body keeps ground contact and follows at a longer
  distance. Toss adds a gentle camera-forward impulse; nothing fragile ever
  breaks from a toss because breakage is not modeled on fall damage at all
  (H4, H8).
- **Backpack**: small items can be stored (Tab). Capacity comes from
  `feel.json` (8). Two-hand items refuse with a polite HUD line.
- **Placement** (`placement` in `player.gd`): while holding, a ghost marker
  shows the raycast landing spot with a validity label (icon plus words,
  never color alone, C5). R rotates the held item in 45 degree steps (or
  freely if the advanced toggle says so, H6). Interact places it there.
- **Tool belt** (`tool_belt.gd` + `data/tools.json`): each tool has tags it
  is good with, tags it is odd with, and outcome weights. `resolve()` turns
  (tool, object tags, object id) into one of the five canonical outcomes
  (correct, crooked, temporary, funny, new problem, secret). Deterministic
  per object, so modders can extend the tables (I1).
- **Repair** (`repair_target.gd`): hold Interact with a tool selected. The
  progress ring (HUD bar) fills while held and the tool applies. Triple
  feedback is mandatory (S2): damage meshes shrink away, particles burst,
  foley plays, and at completion the object does a small wobble-settle.
  Multi-step targets (the shelf) advance through stages: unscrew, replace
  part, reassemble (S1).
- **Cleaning** (`cleanable.gd`): two steps, spray then wipe (S3). Dirt is
  flat decal boxes that shrink in stages (S4), each with its own sound.
- **Jobs** (`jobs.json` + glue in `main.gd`): job board reads cards, E
  accepts, objective line tracks the active job, completion pays
  base fee plus star tip plus discovery bonuses (E2). Stars are fuzzy:
  accuracy maps to 0 to 3 with a forgiving done threshold (S9).
- **Sorting** (`sorting_zone.gd`): garage zones (love shelf, memory shelf,
  heavy corner, yellow odd crate). Each holdable carries `love_score`,
  `memory_per_gram` style tags in `jobs.json` data. Soft heuristic scoring
  keeps freedom fun (S5); Herbert's dialogue teaches the rules (S6).
- **Residents** (`collector_npc.gd`, wanderers in `main.gd`): chibi capsule
  people with idle sway. Herbert stands at the job site and reacts live
  (T4). Memory records per resident live in GameState (T7): jobs done, mood,
  notable events, would-recommend flag.
- **Economy** (`economy.json`): Buttons currency (Gate G4 proposal),
  reputation levels by XP, catalog with next-morning parcel delivery (E3).
- **Audio** (`audio_fx.gd`): layered foley per material. Every holdable
  must name a material (wood, metal, fabric, plush) and pickup/putdown
  sounds for that material must exist, or the object does not ship (A6).
- **HUD** (`hud.gd`): prompt line, progress ring, dialogue box with portrait
  initial, notebook panel (folds in hints after about 3 stuck minutes, S10),
  backpack list, options panel, title screen.

## Saves

`GameState` serializes to JSON under `user://saves/`:

- `autosave.json`, written on job completion, day changes and quit.
- `slot1.json` to `slot3.json` manual slots (Menu from the notebook; the
  prototype exposes save buttons on the title screen).
- `backup1.json`, `backup2.json`: before overwriting the autosave, the old
  autosave rotates into backup1 and backup1 into backup2.

On Windows, `user://` resolves inside the user's AppData folder, so saves
survive reinstalls and updates and never sit next to the exe (P5). Save
shape versioning: `save_version` integer in every file; loaders fill missing
keys from defaults so last milestone's save still opens.

## Determinism and the future co-op seam

World edits that matter (object transforms, repair stages, cleaning stages)
are stored as state, not as node side effects. Presentation nodes are
rebuilt or synced from state on load. Outcome resolution is a pure function
of (tool id, object id, tags), which is the property a future lockstep or
host-authoritative mode would need. Nothing here uses wall-clock time for
gameplay; the abstract day counter is a plain integer (T10).
