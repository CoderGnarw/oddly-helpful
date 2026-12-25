# Decisions and approval gates

The brief names five gates where the owner approves creative choices
(Section 10). This first build was prepared in a fully autonomous run, so
each gate carries a clearly flagged recommendation. Override any of them by
editing the cited file; nothing is load-bearing beyond its own system.

## Gate G1: tech stack (M0)

Recommendation adopted: **Godot 4.4-stable, GDScript, Compatibility
renderer, Inno Setup 6 installer.** Rationale in TECH_STACK.md.
Flagged for owner override: yes, simply reply on the M0 issue or open a new
one. Changing engines later touches project and pipeline files only.

## Gate G2: the collector and Job 1 rules (M5 start)

Recommendation adopted for the prototype, flagged for override:

- **Name:** Herbert Pinn. Catchphrase: "Everything has its place. Mostly
  the floor." Personality: completely sincere, never the butt of the joke,
  reads his own chaos like a catalog.
- **Look (art pass):** tall, round, terracotta cardigan, serious eyebrows,
  big careful hands. Prototype: a capsule gentleman with a cardigan color.
- **Sorting system, three absurd but consistent rules,** taught by his
  rambling hints, never by a rulebook UI:
  1. Sort by how much he loves each object. Most loved lives near his chair
     cushion (the love shelf). The duck is beloved above reason.
  2. Sort by memories per gram. Light and full of memory goes on the memory
     shelf. Heavy and forgettable goes to the far heavy corner.
  3. Anything that hums, glows, or vaguely threatens goes in the yellow odd
     crate, no questions asked, lid firmly on.
- **Garage contents:** plush duck, teapot, toolbox, wooden crate, cushion,
  single candlestick, jar of interesting screws, old tennis racket,
  lawnmower (two-hand), lamp that hums slightly, box of buttons, framed
  photograph of an unremarkable fence. Each object carries love, memory and
  oddness tags in `game/data/jobs.json` adjacent data (`sorting_objects` in
  main.gd build data, mirrored to strings for names).

## Gate G3: Job 2 badly-fixed object (M5)

Proposed candidates from the brief:

1. A rocking chair that now rocks sideways.
2. A shelf held up by hope and duct tape.
3. A doorbell that rings the neighbor's house instead of his.

Adopted default per brief fallback: **candidate 2, the hope-and-duct-tape
shelf**, flagged here and in the PR description. It carries the showcase
multi-step repair (unscrew, replace bracket, reassemble). The sideways
rocking chair exists in the garage as a gag prop with a funny mallet
reaction, so candidate 1 readers still get their moment.

## Gate G4: currency and reputation names (M7)

Recommendation adopted, flagged for override:

- **Currency: Buttons.** You earn Buttons. The HUD says "Buttons: 25".
  Prices are small and cozy (a poster costs 15, the mystery wrench 40).
- **Reputation levels, rising:** Odd Apprentice, Handy Neighbour, Trusted
  Fixer, Street Staple, Local Legend. XP thresholds in
  `game/data/economy.json`. The workshop wall sign shows the current level.

Renaming is a strings-file edit plus one data key (see MODDING.md).

## Gate G5: installer branding (M9)

Recommendation adopted, flagged for override:

- **Publisher shown in Windows:** Oddly Helpful Project.
- **Product name:** Oddly Helpful. Install folder: `OddlyHelpful` under
  Program Files (`{autopf}\OddlyHelpful`).
- **File name:** `OddlyHelpful-Setup-v{VERSION}.exe`, exactly as the brief
  specifies, plus `checksums.txt` and an optional portable zip.
- **Icon direction:** a warm wrench crossed with a small duck-head curl,
  honey on cream. The placeholder icon shipped today is generated in-repo
  (`installer/oddly-helpful.ico`) and the art pass replaces it.
- Installer is unsigned in v1; SmartScreen wording is documented honestly
  in the install guide. Code signing is on ROADMAP.md.

## Small decisions worth knowing

- Save slot keys (1, 2, 3) on the title screen and notebook write manual
  slots; Continue loads the newest of autosave then slots.
- Days advance when a job completes or when the player sleeps in the
  workshop bunk. Parcels bought today arrive tomorrow morning either way,
  so there is always a way forward.
- The done threshold for star jobs is forgiving on purpose: placing every
  sorting item somewhere counts as done with at least 1 star; accuracy
  earns the rest. Being done is easy, excellence is the mastery layer (S9).
