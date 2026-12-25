# Modding and tweaking guide

Written for the owner first: curiosity assumed, expertise not required.
Golden rule: **numbers live in `game/data/`, sentences live in
`game/strings/en.strings`.** If you can change it without opening a script,
this guide shows where. Scripts are for behaviors, not values.

Open the project in Godot 4.4 (see docs/dev-setup.md) and use the FileSystem
dock on the left. Every JSON file opens in a plain text editor too; Godot
will not mind.

## How to change money earned per job

1. Open `game/data/jobs.json`.
2. Find the job. `base_fee` is the guaranteed pay in Buttons.
3. Star tips live in `game/data/economy.json` under `star_tip`. Give more
   for 3 stars by raising the third number.
4. Discovery bonuses (secret solutions, extra fixes) are `discovery_bonus`
   in the same file. Cozy means small: 10 to 20 Buttons feels like a wink,
   not a wage.

Test it: finish the job, watch the HUD toast count the fee, tip and bonus
separately. That breakdown is deliberate, so you can feel each number.

## How to make the rubber mallet funnier

The mallet's comedy is data in `game/data/tools.json`:

- `odd_tags`: which kinds of objects it botches charmingly.
- `outcome_weights`: how often each outcome happens on those objects.
  `crooked` tilts the object and it stays tilted. `funny` plays a gag sound
  plus a Herbert line from the strings file. `new_problem` adds a visible
  side effect (the squeaky stool leg). `temporary` leaves a duct-tape patch
  visual. `secret` is reserved for the one clever solution per job.

To add a mallet line, open `game/strings/en.strings`, find the `mallet_*`
keys, and write a new line. Deadpan and warm: the situation is funny, never
the person. Format is `key=Your sentence.` No code changes needed.

## How to change how carrying feels

Everything about hands and feet is in `game/data/feel.json`, grouped with
plain comments in this file:

- `walk_speed`, `sprint_speed`, `crouch_speed`: metres per second. Cozy
  walking is about 4.2. Faster starts to feel like rushing.
- `hop_velocity`: the modest little hop. Keep it small on purpose; it must
  never break a placement puzzle (H10).
- `hold_distance`, `wobble_stiffness`, `wobble_damping`: how far in front of
  the camera held things float and how springy the wobble is. Raise damping
  if objects feel seasick; lower stiffness if they feel glued on.
- `backpack_capacity`: 8 today. Two-hand items never fit, whatever you set.
- `heavy_speed_multiplier`: how much slower two-hand carries walk.
- `rotate_step_degrees`: 45 by default (H6). The free-rotation toggle is an
  options setting, not a data value.

Change one number, run the game, carry the same crate twice. Feel tuning is
two runs minimum per number; that is the house rule from the brief.

## How to add a sentence to a character

1. Open `game/strings/en.strings`.
2. Add a line like `herbert_hint_love2=The duck is loved most near the chair.`
   Keys use lowercase with underscores. Sort order does not matter.
3. Find where Herbert's lines are listed in `game/data/jobs.json` (the
   `hint_keys` list per job) and add your key in the order you want him to
   ramble through them.

He delivers hints one at a time as you talk to him, and the notebook keeps
any hint he has given (S10). If a key is missing, the game shows the key
name in brackets instead of crashing, so typos are easy to spot in testing.

## How to add an odd wording for a wrong tool

All five outcomes are wired in `game/scripts/tool_belt.gd`. The funny part
is text plus small staged effects, mostly in `en.strings` (`outcome_*`
keys) and per-object rows in `tools.json`. A brand-new signature gag usually
needs one authored moment in the job's script; the systemic table handles
the everyday cases (I1).

## How to rename the currency or reputation levels

Gate G4 proposals live in `game/data/economy.json`: `currency_name_key`
points at a string (Buttons today), and `reputation_levels` lists names in
rising order with their XP thresholds. The Strings file holds the actual words.
The workshop wall sign reads them live, so rename away and check the sign.

## How to add a workshop decoration (catalog)

1. `economy.json`, `catalog` list: id, name key, price, `kind` cosmetic.
2. `main.gd` has a `cosmetic_spots` dictionary mapping ids to where things
   appear. A poster goes on a wall spot; a plant on the sill.
3. The parcel arrives the next in-game morning by the workshop door (E3).

Prices stay cozy: cosmetics are treats, not goals.

## Where NOT to edit casually

- `game/project.godot` input actions: renaming an action silently breaks
  the controller. Rebinding happens in the options menu instead (C3).
- Save shape keys in `game_state.gd`: renaming a key orphans old saves.
  Add new keys with defaults; loaders already fill missing ones.
- Audio file names in `audio_fx.gd`: every holdable material needs pickup
  and putdown sounds (A6). Add the wav first, then reference it.
