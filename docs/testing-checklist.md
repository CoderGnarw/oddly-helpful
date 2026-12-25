# Testing checklist (per milestone)

Copy this into every milestone PR and tick what you truly ran. A step you
did not run stays unticked; that honesty is the point of the list.
Concrete steps first, philosophy never.

## Boot and first minute

- [ ] Fresh build launches to the title screen with no console errors.
- [ ] New Game reaches the workshop; mouse grabs on first click.
- [ ] Controls card is findable in the notebook within 30 seconds.
- [ ] First object pickup happens within 2 minutes of curious wandering.

## Movement feel (M1)

- [ ] Walk, sprint and crouch all feel distinct and calm.
- [ ] Curbs and thresholds step over automatically, every time.
- [ ] Hop is modest: playful, never enough to break a placement.
- [ ] Head bob off looks steady; FOV slider visibly widens the view.
- [ ] Camera smoothing on and off both feel acceptable.

## Handling (M2): the heart

- [ ] Plush duck pickup: fabric squish sound, no break on toss onto bed.
- [ ] Wooden crate: layered wood pickup and putdown, wobble settles fast.
- [ ] Metal toolbox: metal clink layers, distinct from wood.
- [ ] Held object turns with you without clipping walls rudely.
- [ ] Heavy lawnmower slows walking, blocks sprint and backpack.
- [ ] Small items store in backpack (Tab); capacity refuses politely.
- [ ] Toss arc is gentle; nothing fragile ever breaks from a toss.
- [ ] Placement ghost label shows OK or blocked in words plus icon.
- [ ] R rotates in 45 degree steps and placement honors the angle.

## Systems (M3)

- [ ] Wrench on the stool: ring fills, damage fades, particles, wobble-settle.
- [ ] Mallet on the shelf (stage 1): crooked tilt persists, funny line plays.
- [ ] Duct tape on the bracket (stage 2): temporary patch visual, progress.
- [ ] Mystery wrench on the stool leg: new problem appears, fixable after.
- [ ] Mystery wrench on the shelf (stage 3): secret hum, bonus paid.
- [ ] Spray then wipe cleans the dirty mug in visible stages.
- [ ] Wipe before spray does nothing harmful and explains itself.
- [ ] Every object shipped has pickup and putdown sounds (A6).

## Jobs, world and saves (M4 to M6)

- [ ] All three collector jobs accept and complete in any order.
- [ ] Herbert reacts live while you work, not only at the end.
- [ ] Stuck 3 minutes: notebook gains a gentle hint, never auto-opens.
- [ ] Finish a job: fee, star tip and bonuses itemize in Buttons.
- [ ] Day advances; bought parcels wait by the door next morning.
- [ ] Save, quit, relaunch, Continue: world state matches exactly.
- [ ] Manual slots 1 to 3 load older states; backups rotate on overwrite.
- [ ] Uninstall and reinstall keeps AppData saves (installer pass, M9).

## Release hygiene

- [ ] No string in code that bypasses en.strings (Python check green).
- [ ] No em dashes in docs, text, commits or release notes (check green).
- [ ] Street smoke frame time sane on the test PC (P4 target, M8 proves).
- [ ] Installer installs, launches, uninstalls cleanly on a clean machine.
