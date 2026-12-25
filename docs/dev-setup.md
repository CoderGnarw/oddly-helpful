# Developer setup

You need: a Windows, macOS or Linux machine for editing (releases build on
Windows runners), Godot 4.4-stable, and git. No other installs. The Python
checks in `tests/` run with any Python 3.10+.

## Get the game running

1. Clone the repo and open the `game` folder in Godot 4.4:
   `godot --path game` or use the Godot Project Manager's Import button and
   point it at `game/project.godot`.
2. Press Play (F5) in the editor, or run headless checks as CI does:
   - Import: `godot --headless --path game --import`
   - Smoke test: `godot --headless --path game -- --smoke-test`
     The game boots, builds the street, idles two seconds, prints
     `SMOKE_TEST_PASS`, and exits with code 0. CI treats anything else as
     red.
3. Run the data tests: `python -m unittest discover tests -v`

## Build the Windows game

Godot needs export templates once (Editor, Manage Export Templates, or let
CI do it). Then:

```
godot --headless --path game --export-release "Windows Desktop" build/windows/OddlyHelpful.exe
```

The version stamp comes from `game/version.txt`, which CI rewrites from the
git tag with `scripts/stamp_version.py` before exporting. Locally it reads
`0.1.0-dev`; the title screen shows it bottom-right.

## Build the installer locally (Windows only)

Install Inno Setup 6, then from the repository root:

```
"C:\Program Files (x86)\Inno Setup 6\ISCC.exe" /DAppVersion=0.1.0-dev /DAppVersionNumeric=0.1.0.0 /DAppSource=%CD%\game\build\windows installer\oddly-helpful.iss
```

Output lands in `installer/output/`. The three defines are the contract
between release.yml and the script; keep them spelled that way.

## Where saves and logs live

Godot's `user://` resolves per platform. On Windows that is roughly
`%APPDATA%\Godot\app_userdata\OddlyHelpful\`, with our saves under `saves\`
and settings in `settings.cfg`. Nothing gameplay-related is ever written
next to the exe (P5). Crash logs are written to the same folder as
`oddly-helpful.log`; the friendly in-game dialog points bug reporters to
GitHub Issues and that file (P6).

## Repo habits worth keeping

- One branch per milestone, PRs with the testing checklist filled in.
- Small commits, plain messages, no em dashes anywhere (Section 9).
- New player text goes in `game/strings/en.strings` with a key. The Python
  test suite fails if code asks for a key that does not exist.
- Tunable values go in `game/data/*.json`, documented in MODDING.md.
