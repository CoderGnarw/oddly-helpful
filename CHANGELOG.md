# Changelog

Friendly notes for players first, developers second. Versions follow
Semantic Versioning. Unreleased work sits at the top, newest first.

## [Unreleased]

Work in progress on the branch that becomes the next release below.

## [0.1.0-pre.1] - prototype series

First playable prototype series (M0 to M3 systems, job framework and one
street graybox). This is a playtest build, not the finished v0.1.0.

- Repository, pipeline and installer scaffold (M0). Tagging a version now
  builds a Windows installer on GitHub Actions and attaches it to Releases.
- First-person movement with walk, sprint, crouch, step-over, a modest hop,
  and comfort options: FOV slider, head-bob toggle, smoothing toggle (M1).
- Grab, carry with soft physics wobble, two-hand heavy carry, backpack,
  gentle toss, ghost placement with 45 degree rotation (M2).
- Repair with progress feedback, spray-then-wipe cleaning, tool belt with
  wrench, screwdriver, spray, cloth, rubber mallet, duct tape and the
  mystery wrench. Wrong tools can fix crookedly, fix temporarily, cause
  something funny, create a new problem, or reveal something secret (M3).
- The workshop, a street, Herbert's house and garage, job board cards for
  the three collector jobs, sorting zones, a badly-fixed shelf to repair in
  three stages, and a display shelf to fill with ordinary treasures.
- Buttons economy pilot: jobs pay a base fee plus star tips and discovery
  bonuses, the mail-order catalog sells the odd tools and decorations, and
  parcels arrive the next morning.
- Saves in your user data folder: autosave, three manual slots and two
  rotating backups.

Known rough edges are honest ones: art and sound are warm placeholders,
Herbert is a friendly capsule gentleman until the art pass, and the
thank-you ending scene arrives with the M5 and M6 content pass. See
KNOWN_ISSUES.md for the living list.

## [0.0.1-pre.1]

- Pipeline test release: proves tag to installer automation end to end on
  GitHub Actions before gameplay milestones ride on it.
